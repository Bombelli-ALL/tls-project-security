#!/usr/bin/env bash
# Install or renew the server certificate without downtime.
# Usage: sudo scripts/install-cert.sh app.key app.chain.pem
# app.chain.pem = server certificate first, then the intermediate CA certificate.
set -euo pipefail

KEY="${1:-}"; CHAIN="${2:-}"
TLS_DIR=/etc/nginx/tls

[[ $EUID -eq 0 ]] || { echo "Run with sudo."; exit 1; }
[[ -f "$KEY" && -f "$CHAIN" ]] || { echo "Usage: sudo $0 <key> <chain.pem>"; exit 1; }

kh=$(openssl pkey  -in "$KEY"   -pubout 2>/dev/null | openssl sha256)
ch=$(openssl x509  -in "$CHAIN" -noout -pubkey 2>/dev/null | openssl sha256)
[[ "$kh" == "$ch" ]] || { echo "ERROR: the private key does not match the certificate."; exit 1; }

echo "Certificate being installed:"
openssl x509 -in "$CHAIN" -noout -subject -issuer -serial -dates
openssl x509 -in "$CHAIN" -noout -ext subjectAltName 2>/dev/null || true

stamp=$(date +%Y%m%d-%H%M%S)
cp -p "$TLS_DIR/app.key"       "$TLS_DIR/app.key.bak.$stamp"
cp -p "$TLS_DIR/app.chain.pem" "$TLS_DIR/app.chain.pem.bak.$stamp"

install -m 640 -g www-data "$KEY"   "$TLS_DIR/app.key"
install -m 644             "$CHAIN" "$TLS_DIR/app.chain.pem"

if nginx -t; then
  systemctl reload nginx
  echo "OK: certificate installed and nginx reloaded (no restart, no downtime)."
else
  echo "nginx test failed: rolling back."
  cp -p "$TLS_DIR/app.key.bak.$stamp"       "$TLS_DIR/app.key"
  cp -p "$TLS_DIR/app.chain.pem.bak.$stamp" "$TLS_DIR/app.chain.pem"
  nginx -t && systemctl reload nginx
  exit 1
fi
