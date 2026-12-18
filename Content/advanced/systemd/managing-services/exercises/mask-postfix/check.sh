set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
link=/etc/systemd/system/postfix.service

state=$(systemctl is-enabled postfix 2>/dev/null)
active=$(systemctl is-active postfix 2>/dev/null)
if [ "$state" = masked ] && [ "$(readlink "$link" 2>/dev/null)" = /dev/null ]; then
    [ "$active" = active ] && fail "postfix is masked, but it's still running: masking only prevents future starts. Stop it as well."
    pass "postfix is stopped and masked: $link points to /dev/null, so nothing can start it."
fi
[ "$state" = disabled ] && [ "$active" != active ] && fail "postfix is stopped and disabled, but disabled units can still be started by hand or by other units. Mask it."
[ "$state" = disabled ] && fail "postfix is disabled, but it's still running, and disabling doesn't prevent manual starts. Mask it and stop it."
fail "postfix is $state and $active. It should be stopped and impossible to start."
