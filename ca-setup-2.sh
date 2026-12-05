#!/usr/bin/env bash
# Project 18 - Phase 1: build the lab PKI (root CA + intermediate CA).
# Usage: scripts/ca-setup.sh            (no sudo needed)
# Optional: BASE=/path/to/ca  ./ca-setup.sh
set -euo pipefail

BASE="${BASE:-$HOME/tls-lab/ca}"
ROOT="$BASE/root"
INT="$BASE/intermediate"

if [[ -e "$ROOT/certs/root.crt" ]]; then
  echo "A CA already exists in $BASE. Remove it first if you really want to start over:"
  echo "  rm -rf $BASE"
  exit 1
fi

echo "[1/7] Creating folders and CA database files"
for d in "$ROOT" "$INT"; do
  mkdir -p "$d"/{certs,crl,newcerts,private,csr}
  chmod 700 "$d/private"
  touch "$d/index.txt"
  echo "unique_subject = no" > "$d/index.txt.attr"
  echo 1000 > "$d/serial"
  echo 1000 > "$d/crlnumber"
done

echo "[2/7] Writing root openssl.cnf"
cat > "$ROOT/openssl.cnf" <<EOF
[ ca ]
default_ca = CA_default

[ CA_default ]
dir               = $ROOT
certs             = $ROOT/certs
crl_dir           = $ROOT/crl
new_certs_dir     = $ROOT/newcerts
database          = $ROOT/index.txt
serial            = $ROOT/serial
crlnumber         = $ROOT/crlnumber
certificate       = $ROOT/certs/root.crt
crl               = $ROOT/crl/root.crl
private_key       = $ROOT/private/root.key
default_md        = sha256
default_days      = 1825
default_crl_days  = 30
policy            = policy_any
unique_subject    = no
preserve          = no
copy_extensions   = none

[ policy_any ]
countryName         = optional
organizationName    = optional
commonName          = supplied

[ req ]
default_md         = sha256
prompt             = no
distinguished_name = root_dn
x509_extensions    = v3_root_ca

[ root_dn ]
O  = Lab
CN = Lab Root CA

[ v3_root_ca ]
subjectKeyIdentifier   = hash
authorityKeyIdentifier = keyid:always,issuer
basicConstraints       = critical, CA:true
keyUsage               = critical, keyCertSign, cRLSign

[ v3_intermediate_ca ]
subjectKeyIdentifier   = hash
authorityKeyIdentifier = keyid:always,issuer
basicConstraints       = critical, CA:true, pathlen:0
keyUsage               = critical, keyCertSign, cRLSign

[ crl_ext ]
authorityKeyIdentifier = keyid:always
EOF

echo "[3/7] Writing intermediate openssl.cnf"
cat > "$INT/openssl.cnf" <<EOF
[ ca ]
default_ca = CA_default

[ CA_default ]
dir               = $INT
certs             = $INT/certs
crl_dir           = $INT/crl
new_certs_dir     = $INT/newcerts
database          = $INT/index.txt
serial            = $INT/serial
crlnumber         = $INT/crlnumber
certificate       = $INT/certs/intermediate.crt
crl               = $INT/crl/intermediate.crl
private_key       = $INT/private/intermediate.key
default_md        = sha256
default_days      = 90
default_crl_days  = 30
policy            = policy_any
unique_subject    = no
preserve          = no
copy_extensions   = copy

[ policy_any ]
countryName         = optional
organizationName    = optional
commonName          = supplied

[ req ]
default_md         = sha256
prompt             = no
distinguished_name = int_dn

[ int_dn ]
O  = Lab
CN = Lab Issuing CA

[ server_cert ]
basicConstraints       = CA:FALSE
subjectKeyIdentifier   = hash
authorityKeyIdentifier = keyid,issuer
keyUsage               = critical, digitalSignature
extendedKeyUsage       = serverAuth

[ crl_ext ]
authorityKeyIdentifier = keyid:always
EOF

echo "[4/7] Creating the ROOT key and self-signed root certificate (10 years)"
openssl genpkey -algorithm EC -pkeyopt ec_paramgen_curve:P-256 -out "$ROOT/private/root.key"
chmod 400 "$ROOT/private/root.key"
openssl req -config "$ROOT/openssl.cnf" -key "$ROOT/private/root.key" \
  -new -x509 -days 3650 -sha256 -extensions v3_root_ca \
  -out "$ROOT/certs/root.crt"
chmod 444 "$ROOT/certs/root.crt"

echo "[5/7] Creating the INTERMEDIATE key and CSR, then signing it with the root (5 years)"
openssl genpkey -algorithm EC -pkeyopt ec_paramgen_curve:P-256 -out "$INT/private/intermediate.key"
chmod 400 "$INT/private/intermediate.key"
openssl req -config "$INT/openssl.cnf" -new -key "$INT/private/intermediate.key" \
  -out "$INT/csr/intermediate.csr"
openssl ca -config "$ROOT/openssl.cnf" -extensions v3_intermediate_ca \
  -days 1825 -notext -batch \
  -in "$INT/csr/intermediate.csr" -out "$INT/certs/intermediate.crt" 2>/dev/null
chmod 444 "$INT/certs/intermediate.crt"

echo "[6/7] Building the chain file and the first CRLs"
cat "$INT/certs/intermediate.crt" "$ROOT/certs/root.crt" > "$INT/certs/ca-chain.crt"
openssl ca -config "$ROOT/openssl.cnf" -gencrl -out "$ROOT/crl/root.crl" 2>/dev/null
openssl ca -config "$INT/openssl.cnf"  -gencrl -out "$INT/crl/intermediate.crl" 2>/dev/null

echo "[7/7] Verifying"
openssl verify -CAfile "$ROOT/certs/root.crt" "$INT/certs/intermediate.crt"
echo
echo "--- Root certificate ---"
openssl x509 -in "$ROOT/certs/root.crt" -noout -subject -issuer -dates -fingerprint -sha256
openssl x509 -in "$ROOT/certs/root.crt" -noout -ext basicConstraints,keyUsage
echo
echo "--- Intermediate certificate ---"
openssl x509 -in "$INT/certs/intermediate.crt" -noout -subject -issuer -dates -serial
openssl x509 -in "$INT/certs/intermediate.crt" -noout -ext basicConstraints,keyUsage

cat <<EOF

=========================================================
 PKI ready in $BASE
   Root certificate  : $ROOT/certs/root.crt            (give this to clients)
   Intermediate cert : $INT/certs/intermediate.crt
   Chain file        : $INT/certs/ca-chain.crt
   Root private key  : $ROOT/private/root.key          (NEVER copy anywhere)
 Next: Phase 2, issue the server certificate.
=========================================================
EOF
