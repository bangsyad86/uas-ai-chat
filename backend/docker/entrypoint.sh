#!/usr/bin/env bash
set -e

cd /var/www/html

# Sesuaikan port Nginx jika platform cloud (mis. Render) menyuntikkan env PORT.
PORT="${PORT:-8080}"
sed -i "s/listen 8080;/listen ${PORT};/g" /etc/nginx/http.d/default.conf

php artisan config:clear
php artisan config:cache
php artisan route:cache

# Jalankan migrasi otomatis saat container startup (aman untuk redeploy).
php artisan migrate --force || true

php-fpm -D
exec nginx -g "daemon off;"
