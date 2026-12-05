#!/usr/bin/env bash
# Project 18 - Phase 2: issue the server certificate from the lab intermediate CA.
# Usage: scripts/issue-server-cert.sh     (no sudo needed)
# Optional variables: NAME (default app.lab.local)  DAYS (default 90)
#                     PREFIX (default app)          OUT (default ~/tls-lab/server)
set -euo pipefail

BASE="${BASE:-$HOME/tls-lab/ca}"
NAME="${NAME:-app.lab.local}"
DAYS="${DAYS:-90}"
PREFIX="${PREFIX:-app}"
OUT="${OUT:-$HOME/tls-lab/server}"
CLIENT_DIR="${CLIENT_DIR:-$HOME/tls-lab/client}"
INT="$BASE/intermediate"
ROOT="$BASE/root"

[[ -f "$INT/certs/intermediate.crt" ]] || { echo "No CA found in $BASE. Run scripts/ca-setup.sh first."; exit 1; }
mkdir -p "$OUT" "$CLIENT_DIR"

echo "[1/5] Generating the server private key"
openssl genpkey -algorithm EC -pkeyopt ec_paramgen_curve:P-256 -out "$OUT/$PREFIX.key"
chmod 600 "$OUT/$PREFIX.key"

echo "[2/5] Creating the CSR with the exact name in the SAN: $NAME"
openssl req -new -key "$OUT/$PREFIX.key" \
  -subj "/O=Lab/CN=$NAME" \
  -addext "subjectAltName=DNS:$NAME" \
  -out "$OUT/$PREFIX.csr"

echo "[3/5] Signing with the intermediate CA ($DAYS days)"
openssl ca -config "$INT/openssl.cnf" -extensions server_cert \
  -days "$DAYS" -notext -batch \
  -in "$OUT/$PREFIX.csr" -out "$OUT/$PREFIX.crt" 2>/dev/null

echo "[4/5] Building the chain file (server certificate first, then intermediate)"
cat "$OUT/$PREFIX.crt" "$INT/certs/intermediate.crt" > "$OUT/$PREFIX.chain.pem"
cp "$ROOT/certs/root.crt" "$CLIENT_DIR/root.crt"

echo "[5/5] Verifying the certificate against the root"
openssl verify -CAfile "$ROOT/certs/root.crt" -untrusted "$INT/certs/intermediate.crt" "$OUT/$PREFIX.crt"
openssl verify -CAfile "$ROOT/certs/root.crt" -untrusted "$INT/certs/intermediate.crt" \
  -verify_hostname "$NAME" "$OUT/$PREFIX.crt" >/dev/null && echo "      hostname check for $NAME: OK"

echo
openssl x509 -in "$OUT/$PREFIX.crt" -noout -subject -issuer -serial -dates
openssl x509 -in "$OUT/$PREFIX.crt" -noout -ext subjectAltName,extendedKeyUsage,basicConstraints

cat <<EOF

=========================================================
 Server certificate ready
   Private key    : $OUT/$PREFIX.key          (goes to the server only)
   Chain          : $OUT/$PREFIX.chain.pem    (server cert + intermediate)
   Root for client: $CLIENT_DIR/root.crt      (public, give to clients)

 Install on the server:
   sudo scripts/install-cert.sh $OUT/$PREFIX.key $OUT/$PREFIX.chain.pem
=========================================================
EOF
