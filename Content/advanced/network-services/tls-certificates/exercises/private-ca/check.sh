set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/tls-certificates

# The public key inside a certificate and inside a private key, for comparison.
cert_pubkey() { openssl x509 -in "$1" -noout -pubkey 2>/dev/null; }
key_pubkey() { openssl pkey -in "$1" -pubout 2>/dev/null; }
crt=$ws/ca.crt key=$ws/ca.key

[ -f "$crt" ] || fail "There's no ca.crt in ~/lessons/tls-certificates yet."
openssl x509 -in "$crt" -noout 2>/dev/null || fail "ca.crt isn't a PEM certificate. It should start with -----BEGIN CERTIFICATE-----."
[ -f "$key" ] || fail "ca.crt is there, but ca.key, the CA's private key, is missing. Without it the CA can't sign anything."
key_pubkey "$key" >/dev/null || fail "ca.key isn't a private key that openssl can read without a passphrase."
[ "$(cert_pubkey "$crt")" = "$(key_pubkey "$key")" ] || fail "ca.key doesn't belong to ca.crt: their public keys differ. Create the certificate from this key with -key ca.key."
subject=$(openssl x509 -in "$crt" -noout -subject -nameopt RFC2253)
grep -E '^subject=(.*,)?CN=Lab Root CA(,.*)?$' <<<"$subject" >/dev/null || fail "ca.crt's subject is ${subject#subject=}, but it should have the common name Lab Root CA."
[ "$(openssl x509 -in "$crt" -noout -subject)" = "$(openssl x509 -in "$crt" -noout -issuer | sed 's/^issuer=/subject=/')" ] || \
    fail "ca.crt's issuer isn't its own subject. A root CA certificate is self-signed: create it with openssl req -x509."
openssl x509 -in "$crt" -noout -ext basicConstraints 2>/dev/null | grep 'CA:TRUE' >/dev/null || \
    fail "ca.crt isn't marked as a CA (basicConstraints CA:TRUE is missing), so nothing it signs would be accepted."
openssl x509 -in "$crt" -noout -checkend 0 >/dev/null || fail "ca.crt has already expired. Create it again with a sensible -days value."
pass "Your root CA is ready: a self-signed certificate with CA:TRUE, and the private key that matches it. Guard ca.key: whoever has it can issue certificates."
