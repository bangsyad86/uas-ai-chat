<?php

namespace Tests\Feature;

use App\Models\ChatSession;
use App\Models\User;
use App\Services\GroqService;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Mockery;
use RuntimeException;
use Tests\TestCase;

class ChatApiTest extends TestCase
{
    use RefreshDatabase;

    public function test_health_endpoint_returns_ok(): void
    {
        $this->getJson('/api/health')
            ->assertOk()
            ->assertJson(['status' => 'ok']);
    }

    public function test_user_can_register_login_access_me_and_logout(): void
    {
        $register = $this->postJson('/api/auth/register', [
            'name' => 'Budi Santoso',
            'email' => 'budi@example.com',
            'password' => 'Password123!',
            'password_confirmation' => 'Password123!',
            'device_name' => 'windows-test',
        ])->assertCreated()
            ->assertJsonStructure(['user' => ['id', 'name', 'email'], 'token']);

        $token = $register->json('token');

        $this->withToken($token)
            ->getJson('/api/auth/me')
            ->assertOk()
            ->assertJsonPath('user.email', 'budi@example.com');

        $this->withToken($token)
            ->postJson('/api/auth/logout')
            ->assertOk();

        // Login kembali
        $this->postJson('/api/auth/login', [
            'email' => 'budi@example.com',
            'password' => 'Password123!',
        ])->assertOk()
            ->assertJsonStructure(['user', 'token']);
    }

    public function test_chat_session_crud_and_user_isolation(): void
    {
        $userA = User::factory()->create();
        $userB = User::factory()->create();

        // User A buat sesi
        $create = $this->actingAs($userA, 'sanctum')
            ->postJson('/api/sessions', ['title' => 'Diskusi Laravel'])
            ->assertCreated();

        $sessionId = $create->json('session.id');

        // User A lihat daftar & detail
        $this->actingAs($userA, 'sanctum')
            ->getJson('/api/sessions')
            ->assertOk()
            ->assertJsonCount(1, 'sessions');

        $this->actingAs($userA, 'sanctum')
            ->getJson("/api/sessions/{$sessionId}")
            ->assertOk()
            ->assertJsonPath('session.title', 'Diskusi Laravel');

        // User B TIDAK boleh mengakses, mengubah, menghapus, atau mengirim pesan ke sesi User A
        $this->actingAs($userB, 'sanctum')
            ->getJson("/api/sessions/{$sessionId}")
            ->assertForbidden();

        $this->actingAs($userB, 'sanctum')
            ->patchJson("/api/sessions/{$sessionId}", ['title' => 'Hack'])
            ->assertForbidden();

        $this->actingAs($userB, 'sanctum')
            ->deleteJson("/api/sessions/{$sessionId}")
            ->assertForbidden();

        $this->actingAs($userB, 'sanctum')
            ->postJson("/api/sessions/{$sessionId}/messages/stream", ['content' => 'Halo'])
            ->assertForbidden();

        // User A ganti judul & hapus
        $this->actingAs($userA, 'sanctum')
            ->patchJson("/api/sessions/{$sessionId}", ['title' => 'Judul Baru'])
            ->assertOk()
            ->assertJsonPath('session.title', 'Judul Baru');

        $this->actingAs($userA, 'sanctum')
            ->deleteJson("/api/sessions/{$sessionId}")
            ->assertOk();

        $this->assertDatabaseMissing('chat_sessions', ['id' => $sessionId]);
    }

    public function test_stream_message_saves_user_and_assistant_messages(): void
    {
        $user = User::factory()->create();
        $session = ChatSession::create([
            'user_id' => $user->id,
            'title' => 'Percakapan Baru',
        ]);

        $mock = Mockery::mock(GroqService::class);
        $mock->shouldReceive('buildContextMessages')
            ->once()
            ->andReturn([['role' => 'user', 'content' => 'Apa itu Laravel?']]);
        $mock->shouldReceive('streamChat')
            ->once()
            ->andReturnUsing(function (array $messages, callable $onChunk, ?callable $onStatus = null): string {
                if ($onStatus) {
                    $onStatus('Model sedang dimuat...');
                }
                $onChunk('Laravel ');
                $onChunk('adalah framework PHP.');

                return 'Laravel adalah framework PHP.';
            });

        $this->app->instance(GroqService::class, $mock);

        $response = $this->actingAs($user, 'sanctum')
            ->post("/api/sessions/{$session->id}/messages/stream", [
                'content' => 'Apa itu Laravel?',
            ]);

        $response->assertOk();
        $content = $response->streamedContent();

        $this->assertStringContainsString('event: user_saved', $content);
        $this->assertStringContainsString('Model sedang dimuat...', $content);
        $this->assertStringContainsString('event: chunk', $content);
        $this->assertStringContainsString('Laravel ', $content);
        $this->assertStringContainsString('event: done', $content);

        $this->assertDatabaseHas('messages', [
            'chat_session_id' => $session->id,
            'role' => 'user',
            'content' => 'Apa itu Laravel?',
        ]);
        $this->assertDatabaseHas('messages', [
            'chat_session_id' => $session->id,
            'role' => 'assistant',
            'content' => 'Laravel adalah framework PHP.',
        ]);
        $this->assertSame('Apa itu Laravel?', $session->fresh()->title);
    }

    public function test_stream_message_emits_retryable_error_when_model_fails(): void
    {
        $user = User::factory()->create();
        $session = ChatSession::create([
            'user_id' => $user->id,
            'title' => 'Test Error',
        ]);

        $mock = Mockery::mock(GroqService::class);
        $mock->shouldReceive('buildContextMessages')->once()->andReturn([]);
        $mock->shouldReceive('streamChat')
            ->once()
            ->andThrow(new RuntimeException('Batas kuota gratis Groq sedang penuh. Tunggu sebentar lalu coba lagi.'));

        $this->app->instance(GroqService::class, $mock);

        $response = $this->actingAs($user, 'sanctum')
            ->post("/api/sessions/{$session->id}/messages/stream", [
                'content' => 'Halo?',
            ]);

        $response->assertOk();
        $content = $response->streamedContent();

        $this->assertStringContainsString('event: error', $content);
        $this->assertStringContainsString('"retryable":true', $content);
    }
}
