set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/integrity
[ -f "$ws/announce.txt" ] || fail "announce.txt is missing. Use Reset Lesson to recreate it."
[ -f "$ws/release-key.asc" ] || fail "There's no exported public key at ~/lessons/integrity/release-key.asc yet."
grep -q 'PRIVATE KEY BLOCK' "$ws/release-key.asc" && fail "release-key.asc contains a PRIVATE key. Export with --export, never --export-secret-keys, and keep the private key to yourself."
[ -f "$ws/announce.txt.sig" ] || fail "There's no detached signature at ~/lessons/integrity/announce.txt.sig yet."

# Verify like a stranger would: a fresh, empty keyring that only knows the exported public key.
tmp=$(mktemp -d)
chown learner "$tmp"; chmod 700 "$tmp"
cleanup() { runuser -u learner -- gpgconf --homedir "$tmp" --kill all >/dev/null 2>&1; rm -rf "$tmp"; }
asl() { runuser -u learner -- env GNUPGHOME="$tmp" "$@"; }
if ! asl gpg --batch --import "$ws/release-key.asc" >/dev/null 2>&1; then
    cleanup; fail "release-key.asc couldn't be imported. Export it with gpg --armor --export."
fi
uids=$(asl gpg --batch --with-colons --list-keys 2>/dev/null | awk -F: '$1 == "uid" { print $10 }')
case $uids in
    *"<release@linuxcourse.test>"*) ;;
    *) cleanup; fail "The exported key's user ID isn't <release@linuxcourse.test>." ;;
esac
status=$(asl gpg --batch --status-fd 1 --verify "$ws/announce.txt.sig" "$ws/announce.txt" 2>/dev/null)
cleanup
case $status in
    *GOODSIG*) ;;
    *BADSIG*) fail "The signature doesn't match announce.txt. Was the file changed after signing?" ;;
    *NO_PUBKEY*|*ERRSIG*) fail "announce.txt.sig wasn't made by the key in release-key.asc (or isn't a detached signature)." ;;
    *) fail "gpg --verify doesn't accept announce.txt.sig as a detached signature of announce.txt." ;;
esac
pass "A fresh keyring with only release-key.asc verifies your signature. Whether to trust that key is the next question."
