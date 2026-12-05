# Roadmap

| Phase | Content | Status |
|---|---|---|
| 0 | Plan, names, workspace, tool check | done |
| - | HTTPS server on Kali (nginx, temporary certificate, admin login) | done (`setup-server.sh`) |
| 1 | Root CA and intermediate CA, CRL setup | done (`ca-setup.sh`) |
| 2 | Issue the server certificate, install it | done (`issue-server-cert.sh`, `install-cert.sh`) |
| 3 | Failures: wrong name, unknown authority, expired, revoked (CRL) | to do |
| 4 | Renewal without downtime | to do (`install-cert.sh` already reloads gracefully) |
| 5 | Wireshark capture: encrypted vs visible (SNI), TLS vs authorization | to do |
| 6 | Deliverables and CIA analysis | to do |

## Phase 3 hints

- Wrong name: issue a certificate for `other.lab.local` and connect to `app.lab.local`
  (`NAME=other.lab.local PREFIX=other scripts/issue-server-cert.sh`).
- Unknown authority: connect from a client that does not have `root.crt`.
- Expired: sign with a validity already in the past (`openssl ca -startdate ... -enddate ...`).
- Revoked: `openssl ca -config intermediate/openssl.cnf -revoke cert.crt`, regenerate the CRL with
  `-gencrl`, then verify with `-crl_check_all` (TLS clients do not check CRLs by default).

## Phase 4 hint

Run a client loop (`while true; do curl ...; sleep 0.5; done`), issue a new certificate, run
`scripts/install-cert.sh`, and show zero failures and a new serial number.
