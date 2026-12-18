set -euo pipefail
cd /home/learner/lessons/tls-certificates
if [ ! -f ca.crt ] || [ ! -f ca.key ]; then
    openssl genpkey -quiet -algorithm RSA -pkeyopt rsa_keygen_bits:2048 -out ca.key
    openssl req -x509 -new -key ca.key -subj "/CN=Lab Root CA" -days 3650 -out ca.crt
fi
