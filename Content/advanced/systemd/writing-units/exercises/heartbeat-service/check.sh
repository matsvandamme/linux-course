set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
unit=sd-heartbeat.service
file=/etc/systemd/system/$unit
ws=$LEARNER_HOME/lessons/writing-units

[ -f "$file" ] || fail "There's no $file yet. Write the unit file there."
[ "$(systemctl show -P NeedDaemonReload "$unit")" = no ] || fail "$unit changed on disk since systemd last read it. Run sudo systemctl daemon-reload."
[ "$(systemctl show -P LoadState "$unit")" = loaded ] || fail "systemd couldn't load $unit. Run systemd-analyze verify $file to see why."
user=$(systemctl show -P User "$unit")
[ "$user" = learner ] || fail "The unit runs as ${user:-root}. Add User=learner to the [Service] section."
wd=$(systemctl show -P WorkingDirectory "$unit")
[ "${wd%/}" = "$ws" ] || fail "The working directory is ${wd:-not set}, so heartbeat.log would land elsewhere. Set WorkingDirectory=$ws."
restart=$(systemctl show -P Restart "$unit")
case $restart in
    on-failure|always|on-abnormal|on-abort) ;;
    *) fail "Restart= is $restart, so systemd won't bring the service back after a crash. Use Restart=on-failure." ;;
esac
enabled=$(systemctl is-enabled "$unit" 2>/dev/null)
[ "$enabled" = static ] && fail "$unit is static: it has no [Install] section, so it can't be enabled. Add WantedBy=multi-user.target."
[ "$enabled" = enabled ] || fail "$unit is $enabled. Enable it so it starts at boot."
if [ "$(systemctl show -P Result "$unit")" = start-limit-hit ] && ! systemctl is-active --quiet "$unit"; then
    fail "$unit failed too often in a short time, so systemd stopped trying. Fix the cause (systemctl status $unit), then run sudo systemctl reset-failed $unit and start it again."
fi
systemctl is-active --quiet "$unit" || fail "$unit is enabled but not running ($(systemctl is-active "$unit")). Start it, then check its status."
pid=$(systemctl show -P MainPID "$unit")
[ "$(ps -o user= -p "$pid" | tr -d ' ')" = learner ] || fail "The service's main process doesn't run as learner. Restart it after changing User=."
ps -o args= -p "$pid" | grep heartbeat.sh >/dev/null || fail "The main process isn't heartbeat.sh. Point ExecStart= at $ws/heartbeat.sh."

# Crash it, and see whether systemd brings it back.
systemctl reset-failed "$unit" >/dev/null 2>&1
kill -KILL "$pid" 2>/dev/null
for _ in $(seq 1 20); do
    sleep 0.25
    new=$(systemctl show -P MainPID "$unit")
    if systemctl is-active --quiet "$unit" && [ "$new" != 0 ] && [ "$new" != "$pid" ]; then
        pass "Killed PID $pid with SIGKILL, and systemd restarted the heartbeat as PID $new. That's Restart= at work."
    fi
done
fail "After the check killed PID $pid, the service didn't come back. Look at systemctl status $unit."
