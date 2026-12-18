set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh

getent passwd bob >/dev/null || fail "The account bob is missing. Use Reset Lesson to bring him back."
grep -q 'login-marker' /home/bob/.profile 2>/dev/null || fail "bob's ~/.profile has lost its marker line. Use Reset Lesson to restore it."
if [ -e /home/bob/.login-marker ]; then
    pass "bob's ~/.profile ran, so that was a login shell. A plain su bob would have skipped it."
fi
fail "bob's ~/.profile hasn't run yet. A plain su bob starts a non-login shell, which skips it."
