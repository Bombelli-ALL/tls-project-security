#!/usr/bin/env bash
# Start and check the whole lab after a reboot. Usage: scripts/lab-up.sh
NAME="${NAME:-app.lab.local}"
PORT="${PORT:-8443}"
LAB="${LAB:-$HOME/tls-lab}"

echo "IP        : $(hostname -I | awk '{print $1}')"
sudo systemctl start nginx
echo "nginx     : $(systemctl is-active nginx)"
echo "port $PORT : $(sudo ss -tln | grep -c ":$PORT") listener(s)"
echo "hosts     : $(getent hosts "$NAME" || echo 'MISSING - add: 127.0.0.1 '"$NAME"' to /etc/hosts')"
echo "CA chain  : $(openssl verify -CAfile "$LAB/ca/root/certs/root.crt" "$LAB/ca/intermediate/certs/intermediate.crt" 2>&1 | tail -1)"
echo "cert      : $(openssl x509 -in /etc/nginx/tls/app.chain.pem -noout -subject -enddate 2>&1 | tr '\n' ' ')"
echo "https     : $(curl -s -o /dev/null -w '%{http_code}' --cacert "$LAB/client/root.crt" "https://$NAME:$PORT/") (200 = OK)"
