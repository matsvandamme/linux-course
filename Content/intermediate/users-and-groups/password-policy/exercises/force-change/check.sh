set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh

line=$(getent shadow bob) || fail "The account bob is missing. Use Reset Lesson to bring him back."
hash=$(printf '%s' "$line" | cut -d: -f2)
last=$(printf '%s' "$line" | cut -d: -f3)
case $hash in
    '!'*|'*'|'') fail "bob's password is locked or empty now. He needs a working password that he must change; use Reset Lesson and try again." ;;
esac
[ "$last" = 0 ] && pass "Field 3 of bob's shadow line is 0, so his next login will insist on a new password."
fail "bob can keep his password for now: field 3 of his shadow line is a normal date, not 0."
