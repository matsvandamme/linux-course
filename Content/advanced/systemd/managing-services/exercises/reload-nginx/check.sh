set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
record=/var/lib/linuxcourse/systemd-nginx-pid

[ -f "$record" ] && [ -f /etc/nginx/conf.d/sd-status.conf ] || fail "The new nginx site isn't set up. Use Reset Lesson to create it."
systemctl is-active --quiet nginx || fail "nginx isn't running. Use Reset Lesson to start it again, then reload it."
listening=no
for _ in 1 2 3 4 5 6 7 8 9 10; do
    if [ -n "$(ss -Hltn 'sport = :8080' 2>/dev/null)" ]; then listening=yes; break; fi
    sleep 0.2
done
before=$(cat "$record")
now=$(systemctl show -P MainPID nginx)
if [ "$listening" = no ]; then
    fail "nginx is running, but nothing listens on port 8080: it hasn't read the new configuration yet."
fi
if [ "$now" != "$before" ]; then
    fail "nginx serves port 8080, but its main PID changed from $before to $now, so it was restarted. Use Reset Lesson and apply the change with a reload this time."
fi
pass "nginx picked up the new site and kept its main PID $now: a reload, with no interruption for connected clients."
