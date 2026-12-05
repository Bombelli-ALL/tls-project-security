#!/usr/bin/env bash
# Project 18 - HTTPS server setup (Kali / Debian).
# Usage: sudo scripts/setup-server.sh
# Optional variables: SERVER_NAME PORT ADMIN_USER ADMIN_PASS
set -euo pipefail

SERVER_NAME="${SERVER_NAME:-app.lab.local}"
PORT="${PORT:-8443}"
ADMIN_USER="${ADMIN_USER:-student}"
ADMIN_PASS="${ADMIN_PASS:-}"
TLS_DIR=/etc/nginx/tls
WEB_ROOT=/var/www/app
SITE=/etc/nginx/sites-available/app.conf

[[ $EUID -eq 0 ]] || { echo "Run with sudo."; exit 1; }

echo "[1/8] Installing packages"
apt-get update -qq
apt-get install -y -qq nginx apache2-utils openssl curl tshark >/dev/null
systemctl stop nginx 2>/dev/null || true

echo "[2/8] Creating website content"
mkdir -p "$WEB_ROOT/admin"
echo "<h1>$SERVER_NAME - public page</h1>"  > "$WEB_ROOT/index.html"
echo "<h1>admin area - authorized only</h1>" > "$WEB_ROOT/admin/index.html"
chown -R www-data:www-data "$WEB_ROOT"

echo "[3/8] Creating admin user (application-level authorization)"
if [[ -z "$ADMIN_PASS" ]]; then
  ADMIN_PASS="$(openssl rand -base64 12 | tr -d '/+=' | cut -c1-12)"
fi
htpasswd -bc /etc/nginx/.htpasswd "$ADMIN_USER" "$ADMIN_PASS" >/dev/null 2>&1
chmod 640 /etc/nginx/.htpasswd
chgrp www-data /etc/nginx/.htpasswd

echo "[4/8] Preparing TLS directory"
mkdir -p "$TLS_DIR"
chmod 750 "$TLS_DIR"
if [[ ! -f $TLS_DIR/app.key || ! -f $TLS_DIR/app.chain.pem ]]; then
  echo "      No certificate found: creating a 1-day TEMPORARY self-signed one"
  openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:prime256v1 \
    -nodes -days 1 -subj "/CN=temp" \
    -keyout "$TLS_DIR/app.key" -out "$TLS_DIR/app.chain.pem" 2>/dev/null
else
  echo "      Existing certificate kept"
fi
chmod 640 "$TLS_DIR/app.key"
chgrp www-data "$TLS_DIR/app.key"

echo "[5/8] Writing nginx site configuration"
cat > "$SITE" <<EOF
server {
    listen $PORT ssl;
    server_name $SERVER_NAME;

    ssl_certificate     $TLS_DIR/app.chain.pem;
    ssl_certificate_key $TLS_DIR/app.key;
    ssl_protocols       TLSv1.2 TLSv1.3;

    root $WEB_ROOT;
    index index.html;

    access_log /var/log/nginx/app_access.log;
    error_log  /var/log/nginx/app_error.log;

    location /admin/ {
        auth_basic           "Restricted";
        auth_basic_user_file /etc/nginx/.htpasswd;
    }
}
EOF

echo "[6/8] Enabling site and starting nginx"
rm -f /etc/nginx/sites-enabled/default
ln -sf "$SITE" /etc/nginx/sites-enabled/app.conf
nginx -t
systemctl enable --now nginx
systemctl reload nginx

echo "[7/8] Firewall"
if command -v ufw >/dev/null && ufw status | grep -q "Status: active"; then
  ufw allow "$PORT"/tcp >/dev/null && echo "      ufw: port $PORT allowed"
else
  echo "      ufw not active, nothing to do"
fi

echo "[8/8] Self-test"
R="--resolve $SERVER_NAME:$PORT:127.0.0.1"
c1=$(curl -sk $R -o /dev/null -w '%{http_code}' "https://$SERVER_NAME:$PORT/")
c2=$(curl -sk $R -o /dev/null -w '%{http_code}' "https://$SERVER_NAME:$PORT/admin/")
c3=$(curl -sk $R -u "$ADMIN_USER:$ADMIN_PASS" -o /dev/null -w '%{http_code}' "https://$SERVER_NAME:$PORT/admin/")
echo "      public page        : $c1 (expect 200)"
echo "      admin, no login    : $c2 (expect 401)"
echo "      admin, with login  : $c3 (expect 200)"

IP="$(hostname -I | awk '{print $1}')"
cat <<EOF

=========================================================
 Server ready
   URL            : https://$SERVER_NAME:$PORT/
   Server IP      : $IP
   Admin login    : $ADMIN_USER / $ADMIN_PASS
   Certificate    : $TLS_DIR/app.chain.pem (temporary)

 Clients must map the name to the IP, e.g. in their hosts file:
   $IP  $SERVER_NAME other.lab.local
=========================================================
EOF
