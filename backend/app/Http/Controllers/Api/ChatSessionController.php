<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\ChatSession;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Gate;

class ChatSessionController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        $sessions = $request->user()
            ->chatSessions()
            ->withCount('messages')
            ->orderByDesc('updated_at')
            ->get(['id', 'user_id', 'title', 'created_at', 'updated_at']);

        return response()->json([
            'sessions' => $sessions,
        ]);
    }

    public function store(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'title' => ['nullable', 'string', 'max:150'],
        ]);

        $session = $request->user()->chatSessions()->create([
            'title' => trim((string) ($validated['title'] ?? '')) ?: 'Percakapan Baru',
        ]);

        return response()->json([
            'session' => $session->loadCount('messages'),
        ], 201);
    }

    public function show(ChatSession $chatSession): JsonResponse
    {
        Gate::authorize('view', $chatSession);

        $chatSession->load(['messages' => function ($query) {
            $query->select(['id', 'chat_session_id', 'role', 'content', 'created_at'])
                ->orderBy('id');
        }]);

        return response()->json([
            'session' => $chatSession,
        ]);
    }

    public function update(Request $request, ChatSession $chatSession): JsonResponse
    {
        Gate::authorize('update', $chatSession);

        $validated = $request->validate([
            'title' => ['required', 'string', 'max:150'],
        ]);

        $chatSession->update([
            'title' => trim($validated['title']),
        ]);

        return response()->json([
            'session' => $chatSession->fresh()->loadCount('messages'),
        ]);
    }

    public function destroy(ChatSession $chatSession): JsonResponse
    {
        Gate::authorize('delete', $chatSession);

        $chatSession->delete();

        return response()->json([
            'message' => 'Sesi percakapan berhasil dihapus.',
        ]);
    }
}
