set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
target=sd-stack.target
file=/etc/systemd/system/$target

[ -f /etc/systemd/system/sd-app.service ] && [ -f /etc/systemd/system/sd-db.service ] || fail "The demo services are missing. Use Reset Lesson to recreate them."
[ -f "$file" ] || fail "There's no $file yet."
[ "$(systemctl show -P NeedDaemonReload "$target")" = no ] || fail "$target changed on disk since systemd read it. Run sudo systemctl daemon-reload."
[ "$(systemctl show -P LoadState "$target")" = loaded ] || fail "systemd couldn't load $target. Run systemd-analyze verify $file."

systemctl stop "$target" sd-app.service sd-db.service >/dev/null 2>&1
systemctl start "$target" >/dev/null 2>&1 || fail "$target failed to start. Look at systemctl status $target."
sleep 0.3
missing=()
for unit in sd-db.service sd-app.service; do
    systemctl is-active --quiet "$unit" || missing+=("$unit")
done
[ ${#missing[@]} -eq 0 ] || fail "Starting $target didn't start ${missing[*]}. A target pulls in what it Wants= (or what is linked in its .wants/ directory)."
pass "Starting sd-stack.target starts the whole stack. That's all a target is: a named unit whose dependencies do the work."
