set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh

entry=$(getent passwd bob) || fail "bob has disappeared. This exercise keeps the account; use Reset Lesson to bring him back."
shell=$(printf '%s' "$entry" | cut -d: -f7)
hash=$(getent shadow bob | cut -d: -f2)

locked=no
case $hash in '!'*) locked=yes ;; esac
nologin=no
case $shell in /usr/sbin/nologin|/sbin/nologin) nologin=yes ;; esac

if [ $locked = yes ] && [ $nologin = yes ]; then
    pass "bob's password is locked and his shell is nologin. Unlocking later with usermod -U brings back his old password."
fi
[ -z "$hash" ] && fail "bob's password field is empty, which means no password is needed at all. Use Reset Lesson and lock it instead."
[ $locked = yes ] && fail "bob's password is locked, but his shell is still $shell. Set it to /usr/sbin/nologin."
[ $nologin = yes ] && fail "bob's shell is nologin, but his password isn't locked yet: field 2 of his shadow line doesn't start with !."
fail "Nothing has changed for bob yet: his shell is $shell and his password still works."
