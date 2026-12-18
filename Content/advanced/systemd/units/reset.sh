set -euo pipefail
# Undo the units lesson: the mystery service, the failing service and their records.
units=()
for name in otter badger heron lynx marten puffin report-mailer cache-warmer index-builder thumbnailer; do
    units+=("sd-$name.service")
done
for unit in "${units[@]}"; do
    systemctl disable --now "$unit" >/dev/null 2>&1 || true
    rm -f "/etc/systemd/system/$unit"
done
rm -f /usr/local/bin/sd-whisper
rm -f /var/lib/linuxcourse/systemd-units-mystery /var/lib/linuxcourse/systemd-units-failed
systemctl daemon-reload
systemctl reset-failed >/dev/null 2>&1 || true
