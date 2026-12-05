# Acceptance tests

Write the expected result before testing. Save every output in `evidence/`.

| ID | Scenario | Expected result | Status |
|---|---|---|---|
| T0 | CA built (Phase 1) | `intermediate.crt: OK`, root self-signed `CA:TRUE`, intermediate `pathlen:0` | done |
| T1 | Valid certificate | Accepted, `Verify return code: 0 (ok)` | done |
| T2 | Wrong name | Refused: hostname mismatch | to do |
| T3 | Unknown authority | Refused: unable to get local issuer certificate | to do |
| T4 | Expired certificate | Refused: certificate has expired | to do |
| T5 | Revoked (CRL) | Refused: certificate revoked | to do |
| T6 | Renewal | Zero failed requests during reload, new serial | to do |

The project needs one acceptance and three documented refusals (choose three of T2-T5) plus the renewal.

## Phase 1 checks (T0)

```bash
cd ~/tls-lab/ca
openssl x509 -in root/certs/root.crt -noout -subject -issuer -dates
openssl x509 -in root/certs/root.crt -noout -ext basicConstraints,keyUsage
openssl x509 -in intermediate/certs/intermediate.crt -noout -subject -issuer -dates
openssl x509 -in intermediate/certs/intermediate.crt -noout -ext basicConstraints,keyUsage
openssl verify -CAfile root/certs/root.crt intermediate/certs/intermediate.crt
for c in root intermediate; do
  k=$(openssl pkey -in $c/private/$c.key -pubout | openssl sha256)
  x=$(openssl x509 -in $c/certs/$c.crt -noout -pubkey | openssl sha256)
  [ "$k" = "$x" ] && echo "$c: key matches certificate" || echo "$c: MISMATCH"
done
cat root/index.txt intermediate/index.txt.attr
openssl crl -in intermediate/crl/intermediate.crl -noout -issuer -lastupdate -nextupdate
stat -c '%a %n' root/private root/private/root.key intermediate/private/intermediate.key
```

Pass: chain `OK`, both keys match, root `index.txt` has one `V` line, `unique_subject = no`, permissions `700` and `400`.

## T1: valid certificate

```bash
curl --cacert ~/tls-lab/client/root.crt https://app.lab.local:8443/
openssl s_client -connect app.lab.local:8443 -servername app.lab.local \
  -CAfile ~/tls-lab/client/root.crt -verify_hostname app.lab.local </dev/null 2>&1 \
  | grep -E "Verify return code|Protocol"
```

Pass: the HTML page and `Verify return code: 0 (ok)`.

## Server checks

```bash
curl --cacert ~/tls-lab/client/root.crt -o /dev/null -w "no login   : %{http_code}\n" https://app.lab.local:8443/admin/
curl --cacert ~/tls-lab/client/root.crt -o /dev/null -w "with login : %{http_code}\n" -u student:PASSWORD https://app.lab.local:8443/admin/
```

Pass: `401` without credentials, `200` with them. TLS succeeds in both cases; the application decides separately who may enter.
