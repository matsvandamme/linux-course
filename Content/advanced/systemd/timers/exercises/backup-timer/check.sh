set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
timer=sd-backup.timer
file=/etc/systemd/system/$timer

[ -f /etc/systemd/system/sd-backup.service ] || fail "sd-backup.service is missing. Use Reset Lesson to restore it."
[ -f "$file" ] || fail "There's no $file yet."
[ "$(systemctl show -P NeedDaemonReload "$timer")" = no ] || fail "$timer changed on disk since systemd read it. Run sudo systemctl daemon-reload."
[ "$(systemctl show -P LoadState "$timer")" = loaded ] || fail "systemd couldn't load $timer. Run systemd-analyze verify $file."
[ "$(systemctl show -P Unit "$timer")" = sd-backup.service ] || fail "The timer doesn't activate sd-backup.service. Name it sd-backup.timer and leave out Unit=, or set Unit=sd-backup.service."
calendar=$(systemctl show -P TimersCalendar "$timer")
[ -n "$calendar" ] || fail "The timer has no OnCalendar= setting, so it isn't tied to the clock."
schedules=$(printf '%s\n' "$calendar" | grep -o 'OnCalendar=[^;]*' | sed 's/^OnCalendar=//; s/ *$//')
printf '%s\n' "$schedules" | grep -x '\*-\*-\* 02:30:00' >/dev/null \
    || fail "The timer's schedule is \"$(printf '%s' "$schedules" | head -n 1)\", which isn't every day at 02:30. Test expressions with systemd-analyze calendar."
[ "$(printf '%s\n' "$schedules" | grep -c .)" -eq 1 ] || fail "The timer has more than one OnCalendar= schedule. Keep only the daily 02:30 one."
[ "$(systemctl show -P Persistent "$timer")" = yes ] || fail "The schedule is right, but a run missed while the machine was off wouldn't be caught up. Add Persistent=true."
enabled=$(systemctl is-enabled "$timer" 2>/dev/null)
[ "$enabled" = enabled ] || fail "$timer is $enabled. Enable it (it needs WantedBy=timers.target in [Install])."
systemctl is-active --quiet "$timer" || fail "$timer is enabled but not active, so it isn't counting down yet. Start it."
pass "sd-backup.timer is waiting for 02:30. systemctl list-timers shows when it fires next."
