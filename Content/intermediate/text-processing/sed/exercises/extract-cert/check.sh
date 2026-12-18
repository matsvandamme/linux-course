set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/sed
orig=/var/lib/linuxcourse/text-processing/sed-bundle.txt
out=$ws/cert.pem

[ -f "$orig" ] || fail "The exercise isn't set up. Use Reset Lesson to create bundle.txt."
[ -f "$out" ] || fail "There's no cert.pem in ~/lessons/sed yet."

want=$(mktemp)
trap 'rm -f "$want"' EXIT
awk '$0 == "-----BEGIN CERTIFICATE-----" { on = 1 } on { print } $0 == "-----END CERTIFICATE-----" { on = 0 }' "$orig" > "$want"

cmp -s "$out" "$want" && pass "cert.pem holds the certificate, from its BEGIN line to its END line. A range address did all the work."
[ -s "$out" ] || fail "cert.pem is empty. Try your sed command without the redirection and look at what it prints."
grep -q 'PRIVATE KEY' "$out" && fail "cert.pem contains the private key too. Make the range start at the CERTIFICATE line only."
grep -qvxF -f "$orig" "$out" && fail "cert.pem contains lines that aren't in bundle.txt. Print the lines unchanged."
first=$(head -n 1 "$out"); last=$(tail -n 1 "$out")
[ "$first" = "-----BEGIN CERTIFICATE-----" ] || fail "cert.pem should start with the -----BEGIN CERTIFICATE----- line, but starts with \"$first\"."
[ "$last" = "-----END CERTIFICATE-----" ] || fail "cert.pem should end with the -----END CERTIFICATE----- line, but ends with \"$last\"."
fail "cert.pem starts and ends correctly but holds other lines too. Did you forget -n, so that sed printed every line as well?"
