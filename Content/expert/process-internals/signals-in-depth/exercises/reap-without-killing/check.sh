set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
record=/var/lib/linuxcourse/pi-signals-keeper

[ -f "$record" ] || fail "This exercise's starting state is missing. Use Reset Lesson to set it up again."
keeper=$(cat "$record")

if ! ps -o comm= -p "$keeper" 2>/dev/null | grep -x pi-keeper >/dev/null || ps -o stat= -p "$keeper" | grep '^Z' >/dev/null; then
    fail "pi-keeper is gone. Killing the parent clears the zombies, but here the parent is a service that must stay up. Use Reset Lesson and make it reap them itself."
fi
zombies=$(ps -o stat=,ppid=,comm= -u "$LEARNER" | awk -v p="$keeper" '$1 ~ /^Z/ && $2 == p { n++ } END { print n + 0 }')
[ "$zombies" -eq 0 ] && pass "All of pi-keeper's zombies are reaped and pi-keeper is still running. Each SIGCHLD you sent ran its handler, which collected one exit status."
fail "pi-keeper still has $zombies zombie child(ren). It reaps one child each time its SIGCHLD handler runs: keep going, and check with ps after each signal."
