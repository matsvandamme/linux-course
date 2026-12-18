set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh

status=$(dpkg-query -W -f='${db:Status-Abbrev}' sl 2>/dev/null)
case "$status" in
    hi*) pass "sl is on hold: apt upgrade will keep its current version until you run apt-mark unhold sl." ;;
    ii*) fail "sl is installed but not on hold yet (dpkg -l shows ii, not hi)." ;;
    *) fail "sl isn't installed any more. Use Reset Lesson to reinstall it, then put it on hold." ;;
esac
