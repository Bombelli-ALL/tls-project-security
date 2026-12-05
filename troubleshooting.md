# Troubleshooting

| Symptom | Cause and fix |
|---|---|
| `bad interpreter: ... ^M` | Windows line endings. Run `sed -i 's/\r$//' scripts/*.sh` (the repo's `.gitattributes` prevents this when cloning with git) |
| `curl: (6) could not resolve host` | The hosts entry is missing on the machine running curl. Add `<server-ip>  app.lab.local` to its hosts file |
| `curl: (3) URL rejected` | Hidden character from copy and paste. Retype the command |
| `curl: (60)` certificate problem | The client does not have the root. Add `--cacert root.crt` |
| Connection refused | nginx is stopped: `sudo systemctl start nginx` |
| Timeout from the host machine | VM has no Host-only adapter, or its IP changed (`ip -br a`) |
| `nginx -t` cannot load the certificate | Check `ls -l /etc/nginx/tls`; run `scripts/install-cert.sh` again |
| `unable to get local issuer certificate` | The server is not sending the intermediate. `grep -c BEGIN /etc/nginx/tls/app.chain.pem` must print `2` |
| `hostname mismatch` | The URL name differs from the SAN. Use `app.lab.local`, not the IP |
| `key does not match the certificate` | Key and chain come from different runs of `issue-server-cert.sh` |
| `ca-setup.sh` refuses to run | The CA exists. This is intentional. To start over: `rm -rf ~/tls-lab/ca` (every issued certificate becomes invalid) |
| Shared folder empty | `sudo mount -t vboxsf <FolderName> /media/sf_<FolderName>`, and check `groups` contains `vboxsf` |
| Certificate expired | Server certificates last 90 days. Re-run `issue-server-cert.sh` and `install-cert.sh` |

Useful logs:

```bash
sudo tail -f /var/log/nginx/app_error.log
sudo tail -f /var/log/nginx/app_access.log
```
