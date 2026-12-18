set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
prog=$LEARNER_HOME/lessons/strace/bin/pf-fetch
record=/var/lib/linuxcourse/pf-strace-port
[ -x "$prog" ] && [ -f "$record" ] || fail "The program is missing. Use Reset Lesson to rebuild it."
port=$(cat "$record")

out=$(cd "$LEARNER_HOME" && timeout 10 runuser -u "$LEARNER" -- "$prog" 2>&1)
status=$?
if [ "$status" -eq 0 ]; then
    pass "pf-fetch connected: something is listening where the program expects it. Leave it running or stop it, as you like."
fi
fail "pf-fetch still fails (it says: $out). Find the address and port it connects to with strace, then start something that listens there and keep it running."
