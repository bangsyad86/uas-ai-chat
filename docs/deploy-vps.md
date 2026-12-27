# Panduan Deploy Backend Laravel di VPS (Alternatif Cloud Render)

Jika kamu menyewa **VPS Ubuntu** (bisa dibayar via QRIS/VA tanpa kartu kredit), ikuti langkah ringkas berikut untuk menjalankan **Backend Laravel 13 + MySQL + Nginx + HTTPS**, sementara server **Ollama** tetap berjalan di **Modal** (atau di VPS GPU).

## 1. Install Dependensi (Ubuntu 22.04 / 24.04)

```bash
sudo apt update && sudo apt upgrade -y
sudo apt install -y nginx mysql-server git curl unzip software-properties-common
sudo add-apt-repository ppa:ondrej/php -y
sudo apt update
sudo apt install -y php8.4-fpm php8.4-cli php8.4-mysql php8.4-mbstring php8.4-xml php8.4-curl php8.4-zip php8.4-bcmath php8.4-intl
```

Install Composer:
```bash
curl -sS https://getcomposer.org/installer | php
sudo mv composer.phar /usr/local/bin/composer
```

## 2. Buat Database MySQL

```bash
sudo mysql
```
```sql
CREATE DATABASE uas_ai_chat CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
CREATE USER 'uas_user'@'localhost' IDENTIFIED BY 'GANTI_PASSWORD_KUAT';
GRANT ALL PRIVILEGES ON uas_ai_chat.* TO 'uas_user'@'localhost';
FLUSH PRIVILEGES;
EXIT;
```

## 3. Deploy Kode Backend

```bash
cd /var/www
sudo git clone <URL_REPO_KAMU> uas-ai-chat
cd /var/www/uas-ai-chat/backend
sudo chown -R $USER:www-data .
composer install --no-dev --optimize-autoloader
cp .env.example .env
php artisan key:generate
```

Edit `.env` (`APP_ENV=production`, `APP_DEBUG=false`, `APP_URL=https://api.domainkamu.com`, kredensial MySQL, serta `MODAL_ENDPOINT_URL`, `MODAL_KEY`, `MODAL_SECRET`, `AI_MODEL_NAME`), lalu:

```bash
php artisan migrate --force
php artisan config:cache
php artisan route:cache
sudo chown -R www-data:www-data storage bootstrap/cache
```

## 4. Konfigurasi Nginx (Penting untuk SSE Streaming)

Buat `/etc/nginx/sites-available/uas-ai-chat`:
```nginx
server {
    listen 80;
    server_name api.domainkamu.com;
    root /var/www/uas-ai-chat/backend/public;
    index index.php;

    proxy_buffering off;

    location / {
        try_files $uri $uri/ /index.php?$query_string;
    }

    location ~ \.php$ {
        fastcgi_pass unix:/run/php/php8.4-fpm.sock;
        fastcgi_param SCRIPT_FILENAME $realpath_root$fastcgi_script_name;
        include fastcgi_params;
        fastcgi_buffering off;
        fastcgi_request_buffering off;
        fastcgi_read_timeout 360s;
    }
}
```

Aktifkan dan pasang HTTPS gratis (Let's Encrypt):
```bash
sudo ln -s /etc/nginx/sites-available/uas-ai-chat /etc/nginx/sites-enabled/
sudo nginx -t && sudo systemctl reload nginx
sudo apt install -y certbot python3-certbot-nginx
sudo certbot --nginx -d api.domainkamu.com
```
