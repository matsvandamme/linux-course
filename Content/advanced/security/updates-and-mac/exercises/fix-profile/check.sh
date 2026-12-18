set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
p=/etc/apparmor.d/usr.local.bin.sec-report
[ -f "$p" ] || fail "$p is missing. Use Reset Lesson to restore the draft."
if ! out=$(apparmor_parser -Q -K "$p" 2>&1); then
    err=$(printf '%s\n' "$out" | grep -v 'Cache read/write disabled' | head -n 1)
    fail "apparmor_parser still rejects the profile: ${err:-unknown error}"
fi
header=$(grep -E '^[[:space:]]*profile[[:space:]]+sec-report[[:space:]]' "$p" | head -n 1)
[ -n "$header" ] || fail "The profile line (profile sec-report /usr/local/bin/sec-report …) is gone. Fix the draft instead of rewriting it."
case $header in */usr/local/bin/sec-report*) ;; *) fail "The profile no longer attaches to /usr/local/bin/sec-report." ;; esac
printf '%s\n' "$header" | grep -Eq 'flags=\([^)]*complain' || fail "The profile parses now, but it's still in enforce mode. Put it in complain mode with flags=(complain) on the profile line."
for rule in '/etc/hostname r' '/var/log/sec-report.log w' 'deny /etc/shadow r'; do
    grep -qF "$rule" "$p" || fail "The rule \"$rule\" is missing. Keep the draft's rules; only the syntax error and the mode needed changing."
done
pass "The profile parses and is in complain mode: it logs what it would refuse instead of refusing it (explicit deny rules still apply)."
