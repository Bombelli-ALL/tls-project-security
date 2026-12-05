# Architecture and explanation

## The question this lab answers

When a client connects to `https://app.lab.local`, the server says "I am app.lab.local". Anyone can
say that. The client needs a trusted third party that vouches for the claim. A certificate
authority (CA) does that by signing the server's certificate. This lab builds the CA, uses it to
issue a certificate, and tests how clients behave when things go right and wrong.

## Chain of trust

```
Lab Root CA                 self-signed, 10 years, key kept offline
   └── Lab Issuing CA       signed by the root, 5 years, signs servers
         └── app.lab.local  server certificate, 90 days
```

A client that trusts the root checks every signature from the server certificate up to the root.
If every link is valid, the name matches, and the dates are valid, the server is accepted.

## Why two CAs

The root key is the most valuable secret. If it leaks, an attacker can create certificates for any
name and every client would trust them. So the root is used once, to sign the intermediate, and is
then left alone (the "offline root"). The intermediate does the daily signing. If it is
compromised, you revoke it and issue a new one, and clients keep the same root.

## Machines

```
 Client (any OS)                     Kali VM
 ┌──────────────┐   HTTPS :8443    ┌──────────────────────────────────┐
 │ has root.crt │ ───────────────► │ nginx  (/etc/nginx/tls)          │
 │ hosts file   │                  │   app.key + app.chain.pem        │
 └──────────────┘                  │ CA     (~/tls-lab/ca)            │
                                   │   root + intermediate (keys here)│
                                   └──────────────────────────────────┘
```

The CA directory and nginx's TLS directory are separate on purpose. Only `app.key` and
`app.chain.pem` ever reach the web server. Clients only ever receive `root.crt`.

## Files and who may have them

| File | Role | Goes to |
|---|---|---|
| `root.key` | Proves you are the root | nobody, never leaves the CA |
| `root.crt` | Public identity of the root | clients |
| `intermediate.key` | Signs server certificates | stays on the CA |
| `intermediate.crt` | Root's signature over the intermediate | sent by the server in the handshake |
| `app.key` | Server private key | server only |
| `app.chain.pem` | Server certificate then intermediate | server |
| `index.txt`, `serial`, `crlnumber` | The CA's record of what it issued | stays on the CA |
| `*.crl` | List of revoked certificates | clients that check revocation |

The key is a secret used to sign. The certificate is the public statement "this key belongs to
this name, signed by X".

## Settings that matter

- `CA:TRUE` allows a certificate to sign others. Servers get `CA:FALSE`.
- `pathlen:0` stops the intermediate from creating further CAs.
- `keyUsage = keyCertSign, cRLSign` limits CAs to signing certificates and CRLs.
- The server name goes in the SAN (`subjectAltName`). Modern clients ignore the CN.
- `extendedKeyUsage = serverAuth` limits the certificate to TLS server use.
- `unique_subject = no` lets the CA issue a second certificate for the same name (renewal).
- `index.txt` and `serial` are the CA's memory. Revocation marks a line in `index.txt` and
  regenerates the CRL.
- Reload nginx, do not restart it, when swapping certificates: existing connections survive.

## TLS and authorization are separate

TLS proves who the server is and encrypts the traffic. It does not decide who may use the
application. The `/admin/` path demonstrates this: the handshake succeeds for everyone, then the
application answers `401` without credentials and `200` with them.

## CIA view for the report

| Property | How this lab protects it | Remaining limit |
|---|---|---|
| Confidentiality | TLS encrypts content and headers | SNI, IPs, ports, timing, sizes stay visible |
| Integrity | Signatures detect tampering and impersonation | A compromised root breaks all trust at once |
| Availability | Graceful reload keeps service during renewal | Expired or revoked certificates cause refusals |

Risks to discuss: root key compromise (control: offline, restricted permissions), clients that do
not check revocation by default (limit of CRLs), and metadata that HTTPS does not hide.

## Lab simplifications (state these in a report)

- Keys have no passphrase. In production the root key would be encrypted and offline.
- Revocation uses a local CRL file with no distribution point.
- The admin login is HTTP basic authentication, for demonstration only.
