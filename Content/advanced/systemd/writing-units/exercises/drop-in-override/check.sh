set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
unit=sd-greeter.service
vendor=/usr/lib/systemd/system/$unit
record=/var/lib/linuxcourse/systemd-greeter.sha256
dir=/etc/systemd/system/$unit.d

[ -f "$vendor" ] && [ -f "$record" ] || fail "The greeter isn't set up. Use Reset Lesson to install it."
[ "$(sha256sum "$vendor" | awk '{ print $1 }')" = "$(cat "$record")" ] || fail "The vendor file $vendor was edited. A package upgrade would overwrite that; use Reset Lesson and put your change in a drop-in instead."
[ -e "/etc/systemd/system/$unit" ] && fail "/etc/systemd/system/$unit replaces the whole unit. Remove it and use a drop-in directory, $dir, instead."
ls "$dir"/*.conf >/dev/null 2>&1 || fail "There's no drop-in yet: create a .conf file in $dir (sudo systemctl edit $unit does that)."
[ "$(systemctl show -P NeedDaemonReload "$unit")" = no ] || fail "The drop-in exists, but systemd hasn't read it. Run sudo systemctl daemon-reload."
systemctl show -P Environment "$unit" | tr ' ' '\n' | grep -x 'GREETING=Goedemorgen' >/dev/null \
    || fail "systemd's configuration for $unit doesn't set GREETING=Goedemorgen. Check the [Service] header and the spelling in your drop-in."
systemctl is-active --quiet "$unit" || fail "The configuration is right, but $unit isn't running. Start it."
pid=$(systemctl show -P MainPID "$unit")
if ! tr '\0' '\n' < "/proc/$pid/environ" 2>/dev/null | grep -x 'GREETING=Goedemorgen' >/dev/null; then
    fail "systemd knows the new greeting, but the running process was started with the old one. Restart the service."
fi
pass "The greeter says Goedemorgen, and $vendor is untouched. systemctl cat $unit shows both files."
