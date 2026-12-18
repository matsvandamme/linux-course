set -euo pipefail
# Undo the targets lesson: the demo database and app services, the learner's target and any
# drop-ins for them, and the default target (Ubuntu's default.target link points to graphical).
for unit in sd-stack.target sd-app.service sd-db.service; do
    systemctl disable --now "$unit" >/dev/null 2>&1 || true
    systemctl stop "$unit" >/dev/null 2>&1 || true
    rm -f "/etc/systemd/system/$unit" /etc/systemd/system/*.wants/"$unit" /etc/systemd/system/*.requires/"$unit"
    rm -rf "/etc/systemd/system/$unit.d" "/etc/systemd/system/$unit.wants" "/etc/systemd/system/$unit.requires"
done
rm -f /etc/systemd/system/default.target
systemctl daemon-reload
systemctl reset-failed >/dev/null 2>&1 || true
