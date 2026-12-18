set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/tls-certificates

# The public key inside a certificate and inside a private key, for comparison.
cert_pubkey() { openssl x509 -in "$1" -noout -pubkey 2>/dev/null; }
key_pubkey() { openssl pkey -in "$1" -pubout 2>/dev/null; }
crt=$ws/server.crt key=$ws/server.key ca=$ws/ca.crt

[ -f "$ca" ] || fail "There's no ca.crt in ~/lessons/tls-certificates. Create your CA first (previous exercise)."
[ -f "$crt" ] || fail "There's no server.crt in ~/lessons/tls-certificates yet."
openssl x509 -in "$crt" -noout 2>/dev/null || fail "server.crt isn't a PEM certificate."
[ -f "$key" ] || fail "server.crt is there, but server.key is missing."
[ "$(cert_pubkey "$crt")" = "$(key_pubkey "$key")" ] || fail "server.key doesn't belong to server.crt: their public keys differ. Sign a CSR made with server.key."
if ! openssl verify -CAfile "$ca" "$crt" >/dev/null 2>&1; then
    [ "$(cert_pubkey "$crt")" = "$(cert_pubkey "$ca")" ] && fail "server.crt contains the CA's own key. Make a separate key for the server."
    fail "openssl verify -CAfile ca.crt server.crt fails: server.crt isn't signed by your CA (or has expired). Sign it with openssl x509 -req -CA ca.crt -CAkey ca.key."
fi
[ "$(cert_pubkey "$crt")" = "$(cert_pubkey "$ca")" ] && fail "server.crt is the CA certificate itself. Make a separate key and CSR for the server."
openssl x509 -in "$crt" -noout -ext basicConstraints 2>/dev/null | grep 'CA:TRUE' >/dev/null && \
    fail "server.crt is marked CA:TRUE, so it could sign other certificates. Add basicConstraints = CA:FALSE to your extension file."
san=$(openssl x509 -in "$crt" -noout -ext subjectAltName 2>/dev/null | tail -n +2 | sed 's/^ *//')
[ -n "$san" ] || fail "server.crt has no subjectAltName, and browsers ignore the CN. Pass an extension file with -extfile when you sign."
missing=()
for name in www.lab.test localhost; do
    grep -E "(^|[ ,])DNS:$name(,|$)" <<<"$san" >/dev/null || missing+=("DNS:$name")
done
[ ${#missing[@]} -eq 0 ] || fail "server.crt's subjectAltName is $san, but it also needs ${missing[*]}."
pass "server.crt is signed by your CA and names www.lab.test and localhost. openssl verify follows the issuer back to ca.crt and checks the signature."
