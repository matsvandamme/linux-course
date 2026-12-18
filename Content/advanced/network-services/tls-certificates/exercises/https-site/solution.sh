set -euo pipefail
cd /home/learner/lessons/tls-certificates
if [ ! -f ca.crt ] || [ ! -f ca.key ]; then
    openssl genpkey -quiet -algorithm RSA -pkeyopt rsa_keygen_bits:2048 -out ca.key
    openssl req -x509 -new -key ca.key -subj "/CN=Lab Root CA" -days 3650 -out ca.crt
fi
if [ ! -f server.crt ] || [ ! -f server.key ]; then
    openssl genpkey -quiet -algorithm RSA -pkeyopt rsa_keygen_bits:2048 -out server.key
    openssl req -new -key server.key -subj "/CN=www.lab.test" -out server.csr
    cat > server.ext <<'EXT'
basicConstraints = CA:FALSE
keyUsage = digitalSignature, keyEncipherment
extendedKeyUsage = serverAuth
subjectAltName = DNS:www.lab.test, DNS:localhost
EXT
    openssl x509 -req -in server.csr -CA ca.crt -CAkey ca.key -CAcreateserial -days 365 -extfile server.ext -out server.crt 2>/dev/null
fi

sudo tee /etc/nginx/sites-available/ns-tls >/dev/null <<'CONF'
server {
    listen 8443 ssl;
    server_name www.lab.test localhost;

    ssl_certificate     /home/learner/lessons/tls-certificates/server.crt;
    ssl_certificate_key /home/learner/lessons/tls-certificates/server.key;

    root /var/www/html;
    index index.html index.nginx-debian.html;
}
CONF
sudo ln -sf /etc/nginx/sites-available/ns-tls /etc/nginx/sites-enabled/ns-tls

sudo nginx -t 2>/dev/null
if pgrep -x nginx >/dev/null; then sudo nginx -s reload 2>/dev/null; else sudo nginx; fi
for _ in $(seq 50); do
    curl -s -o /dev/null --max-time 1 --cacert ca.crt --resolve www.lab.test:8443:127.0.0.1 https://www.lab.test:8443/ && exit 0
    sleep 0.2
done
exit 1
