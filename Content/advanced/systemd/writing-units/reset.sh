set -euo pipefail
# Undo the writing-units lesson: the sample hello unit, the heartbeat service, the broken clock unit and the
# greeter (its vendor file in /usr/lib and any drop-ins or overrides in /etc).
for unit in sd-hello.service sd-heartbeat.service sd-clock.service sd-greeter.service; do
    systemctl disable --now "$unit" >/dev/null 2>&1 || true
    systemctl stop "$unit" >/dev/null 2>&1 || true
    rm -f "/etc/systemd/system/$unit" /etc/systemd/system/*.wants/"$unit" /etc/systemd/system/*.requires/"$unit"
    rm -rf "/etc/systemd/system/$unit.d" "/run/systemd/system/$unit.d" "/run/systemd/system/$unit"
done
rm -f /usr/lib/systemd/system/sd-greeter.service /var/lib/linuxcourse/systemd-greeter.sha256
systemctl daemon-reload
systemctl reset-failed >/dev/null 2>&1 || true
