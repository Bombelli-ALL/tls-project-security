# TLS certificate lifecycle lab

A small, reproducible lab for **Project 18: complete lifecycle of TLS certificates**. It builds a
private certificate authority (root and intermediate), issues a certificate for a local HTTPS
server, and provides the tests to show how a client behaves when the certificate is valid, wrong,
unknown, expired, revoked, or renewed.

Tested on Kali Linux (Debian based). Everything is plain bash and OpenSSL.

## What you get

| Script | Run as | Purpose |
|---|---|---|
| `scripts/setup-server.sh` | sudo | Installs nginx and builds the HTTPS server on port 8443 with a temporary certificate and an admin login |
| `scripts/ca-setup.sh` | normal user | Builds the root CA and the intermediate CA, plus CRLs |
| `scripts/issue-server-cert.sh` | normal user | Issues the server certificate (SAN `app.lab.local`, 90 days) and builds the chain |
| `scripts/install-cert.sh` | sudo | Installs or renews the certificate with no downtime, with key check and rollback |
| `scripts/lab-up.sh` | normal user | Starts and checks the whole lab after a reboot |

Explanations are in [`docs/architecture.md`](docs/architecture.md), the test list is in
[`docs/tests.md`](docs/tests.md), problems are covered in
[`docs/troubleshooting.md`](docs/troubleshooting.md), and progress is in
[`docs/roadmap.md`](docs/roadmap.md).

## Quick start (on any Debian or Kali machine)

Requirements: Debian-based Linux with internet access, `sudo`, `git`.

```bash
sudo apt update && sudo apt install -y git
git clone https://github.com/<your-user>/tls-cert-lifecycle-lab.git
cd tls-cert-lifecycle-lab
chmod +x scripts/*.sh
```

**1. Build the HTTPS server**

```bash
sudo scripts/setup-server.sh
```

It prints the server IP and the admin login at the end. Save both. The self-test must show
`200`, `401`, `200`.

**2. Add the server name to the hosts file**

On the server itself:

```bash
echo "127.0.0.1  app.lab.local other.lab.local" | sudo tee -a /etc/hosts
```

**3. Build the CA** (no sudo)

```bash
scripts/ca-setup.sh
```

Expect `intermediate.crt: OK`. Everything is created under `~/tls-lab/ca`.

**4. Issue the server certificate** (no sudo)

```bash
scripts/issue-server-cert.sh
```

Expect `app.crt: OK` and `hostname check for app.lab.local: OK`.

**5. Install it on nginx**

```bash
sudo scripts/install-cert.sh ~/tls-lab/server/app.key ~/tls-lab/server/app.chain.pem
```

**6. Test without `-k`** (this is test T1)

```bash
curl --cacert ~/tls-lab/client/root.crt https://app.lab.local:8443/
```

You should get the HTML page. Full checks are in [`docs/tests.md`](docs/tests.md).

## Using a separate client machine

The client must resolve the name and trust only your root.

1. Find the server IP on Kali with `ip -br a`.
2. Add to the client's hosts file (replace the IP):
   ```
   192.168.56.101  app.lab.local other.lab.local
   ```
   Linux and macOS: `/etc/hosts`. Windows: `C:\Windows\System32\drivers\etc\hosts`, edited as
   administrator.
3. Copy `~/tls-lab/client/root.crt` to the client. It is public.
4. Test:
   ```bash
   curl --cacert root.crt https://app.lab.local:8443/            # Linux/macOS
   curl.exe --cacert C:\path\root.crt https://app.lab.local:8443/ # Windows PowerShell
   ```

Do not install the root into the client's system trust store if you plan to run the "unknown
authority" test, because that test needs a client that does not trust it.

## VirtualBox setup

- Adapter 1: NAT (internet for `apt`).
- Adapter 2: Host-only (so the host machine can reach the VM). Do not use Bridged on a real
  network.
- Cloning this repo inside the VM with `git clone` is the easiest way to get the files in. A shared
  folder also works: install `virtualbox-guest-utils`, add yourself to the `vboxsf` group, reboot.

## After a reboot

nginx starts automatically. To check the whole lab:

```bash
scripts/lab-up.sh
```

Everything is fine when nginx is `active`, the CA line ends in `OK`, and `https` shows `200`.
If the VM's IP changed, update the hosts entry on each machine. The CA never needs to be rebuilt.

## Layout of the data created on the machine

```
~/tls-lab/
├── ca/
│   ├── root/          Lab Root CA (key stays here, never copy it)
│   └── intermediate/  Lab Issuing CA
├── server/            app.key, app.crt, app.chain.pem
├── client/            root.crt (public)
└── evidence/          output files for the report
/etc/nginx/tls/        the certificate files nginx actually uses
```

These live outside the repo, so nothing secret is ever committed. `.gitignore` also blocks keys,
CSRs, and password files as a safety net.

## Security rules

- The root and intermediate private keys never leave the CA directory.
- Never commit or send `app.key`; copy it directly (scp or USB). Clients only get `root.crt`.
- This is a lab: keys have no passphrase, revocation is a local CRL, and the admin login is HTTP
  basic authentication. Do not use this setup for real traffic.

## Start over

```bash
rm -rf ~/tls-lab/ca ~/tls-lab/server ~/tls-lab/client   # every issued certificate becomes invalid
sudo systemctl stop nginx
```

then run the steps above again. `ca-setup.sh` refuses to overwrite an existing CA on purpose.

## Project status

Phases 0 to 2 are implemented (server, CA, valid certificate). Phases 3 to 6 (failure tests,
renewal, Wireshark analysis, report) are listed in [`docs/roadmap.md`](docs/roadmap.md).
