#!/bin/sh
set -eu

php artisan config:clear
php artisan migrate --force
php artisan db:seed --class=Database\\Seeders\\DatabaseSeeder --force

PORT_NUMBER=$(printf "%s" "${PORT:-8080}" | sed -E 's/.*[^0-9]([0-9]+)$/\1/')

a2dismod mpm_event mpm_worker >/dev/null 2>&1 || true
a2enmod mpm_prefork >/dev/null 2>&1 || true

cat >/etc/apache2/ports.conf <<EOF
Listen ${PORT_NUMBER}
EOF

cat >/etc/apache2/sites-available/000-default.conf <<EOF
<VirtualHost *:${PORT_NUMBER}>
    ServerName localhost
    DocumentRoot /var/www/html/public

    <Directory /var/www/html/public>
        AllowOverride All
        Require all granted
    </Directory>

    ErrorLog /proc/self/fd/2
    CustomLog /proc/self/fd/1 combined
</VirtualHost>
EOF

exec apache2-foreground
