set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
unit=sd-clock.service
file=/etc/systemd/system/$unit

[ -f "$file" ] || fail "$file is gone. Use Reset Lesson to get it back, then fix it in place."
report=$(systemd-analyze verify "$file" 2>&1)
status=$?
if [ $status -ne 0 ] || [ -n "$report" ]; then
    count=$(printf '%s\n' "$report" | grep -c .)
    fail "systemd-analyze verify still reports $count problem(s). Run it yourself and fix each line it names."
fi
grep -Eq '^[[:space:]]*Type=' "$file" || fail "The Type= line is gone. Fix its value instead of deleting it."
grep -Eq '^[[:space:]]*Restart=' "$file" || fail "The Restart= line is gone. Fix its value instead of deleting it."
[ "$(systemctl show -P Restart "$unit")" != no ] || fail "Restart= is set to no. The service should restart on failure."
[ "$(systemctl show -P NeedDaemonReload "$unit")" = no ] || fail "The file is fixed, but systemd still has the old version loaded. Run sudo systemctl daemon-reload."
state=$(systemctl is-active "$unit")
if [ "$state" != active ] && [ "$(systemctl show -P Result "$unit")" = start-limit-hit ]; then
    fail "$unit failed too often in a short time, so systemd stopped trying. Run sudo systemctl reset-failed $unit, then start it again."
fi
[ "$state" = active ] || fail "The unit file is clean, but $unit is $state. Start it."
pass "sd-clock.service passes verification and is running. Unknown values are ignored with only a warning, so verify is worth running every time."
