<?php

namespace App\Providers;

use Illuminate\Cache\RateLimiting\Limit;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\RateLimiter;
use Illuminate\Support\ServiceProvider;

class AppServiceProvider extends ServiceProvider
{
    /**
     * Register any application services.
     */
    public function register(): void
    {
        //
    }

    /**
     * Bootstrap any application services.
     */
    public function boot(): void
    {
        // Rate limit khusus endpoint chat AI untuk melindungi kuota gratis Groq.
        RateLimiter::for('ai-chat', function (Request $request) {
            $key = $request->user()?->id ?: $request->ip();
            $perMinute = max(1, (int) config('ai.rate_limit_per_minute', 10));
            $perDay = max(1, (int) config('ai.rate_limit_per_day', 100));

            return [
                Limit::perMinute($perMinute)->by("ai-min:{$key}"),
                Limit::perDay($perDay)->by("ai-day:{$key}"),
            ];
        });
    }
}
