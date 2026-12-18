set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh

default=$(systemctl get-default 2>/dev/null)
[ "$default" = multi-user.target ] && pass "The default target is multi-user.target, the old runlevel 3: /etc/systemd/system/default.target now points to it."
[ "$default" = graphical.target ] && fail "The default is still graphical.target."
fail "The default target is ${default:-unset}. It should be multi-user.target."
