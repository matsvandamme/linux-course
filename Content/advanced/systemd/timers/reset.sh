set -euo pipefail
# Undo the timers lesson: the backup timer and service, the learner's crontab lines and at jobs
# that point into ~/lessons/timers, and any sd-* files in /etc/cron.d.
for unit in sd-backup.timer sd-backup.service; do
    systemctl disable --now "$unit" >/dev/null 2>&1 || true
    rm -f "/etc/systemd/system/$unit" /etc/systemd/system/*.wants/"$unit"
    rm -rf "/etc/systemd/system/$unit.d"
done
rm -f /var/lib/systemd/timers/stamp-sd-backup.timer
rm -f /etc/cron.d/sd-*

tmp=$(mktemp)
if crontab -l -u learner > "$tmp" 2>/dev/null; then
    { grep -v '/lessons/timers/' "$tmp" || true; } > "$tmp.keep"
    if grep -Ev '^[[:space:]]*(#|$)' "$tmp.keep" >/dev/null; then
        crontab -u learner "$tmp.keep"
    else
        crontab -r -u learner
    fi
fi
rm -f "$tmp" "$tmp.keep"

for job in $(atq | awk '{ print $1 }'); do
    if at -c "$job" 2>/dev/null | grep 'lessons/timers/' >/dev/null; then
        atrm "$job" || true
    fi
done

systemctl daemon-reload
systemctl reset-failed >/dev/null 2>&1 || true
