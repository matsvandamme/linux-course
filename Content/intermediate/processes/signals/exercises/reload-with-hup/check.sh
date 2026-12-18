set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/signals
record=/var/lib/linuxcourse/processes-signals-greeter

[ -f "$record" ] || fail "greeter isn't set up. Use Reset Lesson to start it."
pid=$(cat "$record")
if [ "$(cat "/proc/$pid/comm" 2>/dev/null)" != greeter ]; then
    pgrep -u "$LEARNER" -x greeter >/dev/null &&
        fail "greeter was restarted, so it's a new process with a new PID. The point is to reload without a restart: use Reset Lesson and send a signal instead."
    fail "greeter (PID $pid) has stopped. Use Reset Lesson to start it again, and this time make it reload rather than end."
fi
wanted=$(sed -n 's/^greeting=//p' "$ws/greeter.conf" 2>/dev/null | tail -n 1)
[ "$wanted" = "Good evening" ] || fail "greeter.conf doesn't say greeting=Good evening yet. Edit the file first."
loaded=$(sed -n "s/^pid $pid loaded greeting: //p" "$ws/greeter.log" 2>/dev/null | tail -n 1)
[ "$loaded" = "Good evening" ] && pass "greeter reloaded its settings and kept PID $pid. That's what SIGHUP means to most daemons."
fail "greeter.conf is updated, but greeter is still using \"$loaded\". It only rereads the file when it gets the right signal."
