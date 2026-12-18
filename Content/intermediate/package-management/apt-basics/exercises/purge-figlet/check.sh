set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
conffile=/etc/emacs/site-start.d/50figlet.el

status=$(dpkg-query -W -f='${db:Status-Abbrev}' figlet 2>/dev/null)
case "$status" in
    ii*) fail "figlet is installed again. The goal is to get rid of it completely, configuration included." ;;
    rc*) fail "figlet is still in state rc: its program is gone but its configuration file $conffile is kept. One more apt command clears it." ;;
esac
[ -e "$conffile" ] && fail "figlet's record is gone, but $conffile is still there."
pass "figlet is purged: no files and no rc record left in dpkg -l."
