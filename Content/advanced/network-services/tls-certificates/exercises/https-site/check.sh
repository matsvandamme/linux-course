set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/tls-certificates

# The public key inside a certificate and inside a private key, for comparison.
cert_pubkey() { openssl x509 -in "$1" -noout -pubkey 2>/dev/null; }
key_pubkey() { openssl pkey -in "$1" -pubout 2>/dev/null; }
crt=$ws/server.crt ca=$ws/ca.crt

[ -f "$ca" ] && [ -f "$crt" ] || fail "ca.crt and server.crt must both be in ~/lessons/tls-certificates. Finish the previous exercises first."

for _ in 1 2 3 4 5; do
    code=$(curl -s -o /dev/null -w '%{http_code}' --max-time 5 --cacert "$ca" \
        --resolve www.lab.test:8443:127.0.0.1 https://www.lab.test:8443/ 2>/dev/null)
    rc=$?
    if [ $rc -eq 0 ]; then
        served=$(timeout 10 openssl s_client -connect 127.0.0.1:8443 -servername www.lab.test </dev/null 2>/dev/null \
            | openssl x509 -noout -fingerprint -sha256 2>/dev/null)
        mine=$(openssl x509 -in "$crt" -noout -fingerprint -sha256)
        [ "$served" = "$mine" ] && \
            pass "https://www.lab.test:8443/ answers (HTTP $code) with your certificate, and curl trusts it through ca.crt alone."
        fail "Port 8443 speaks HTTPS with a certificate your CA signed, but it isn't server.crt. Point ssl_certificate at ~/lessons/tls-certificates/server.crt and reload."
    fi
    sleep 0.4
done

case $rc in
    7|28)
        pgrep -x nginx >/dev/null || fail "nginx isn't running. Test the configuration with sudo nginx -t, then start it with sudo nginx."
        fail "nginx is running, but nothing answers on port 8443. Is your server block enabled in /etc/nginx/sites-enabled, and did you reload?" ;;
    35) fail "Port 8443 answers, but the TLS handshake fails. Does the listen line say listen 8443 ssl; ?" ;;
    60) fail "Port 8443 speaks HTTPS, but curl can't verify its certificate with ca.crt. Is ssl_certificate pointing at server.crt, signed by your CA?" ;;
esac
fail "curl https://www.lab.test:8443/ failed (curl exit status $rc). Look in /var/log/nginx/error.log."
