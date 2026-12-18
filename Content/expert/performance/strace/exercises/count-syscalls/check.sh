set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/strace
prog=$ws/bin/pf-crunch
summary=$ws/summary.txt

[ -x "$prog" ] || fail "The program is missing. Use Reset Lesson to rebuild it."
[ -f "$summary" ] || fail "Save the strace -c summary of pf-crunch to ~/lessons/strace/summary.txt."
grep -q '% time' "$summary" || fail "summary.txt doesn't look like an strace -c table (there is no \"% time\" header). Use: strace -c -o ~/lessons/strace/summary.txt <program>"

scratch=$(mktemp -d)
chown "$LEARNER:$LEARNER" "$scratch"
trap 'rm -rf "$scratch"' EXIT
( cd "$LEARNER_HOME" && timeout 60 runuser -u "$LEARNER" -- strace -c -o "$scratch/own.txt" "$prog" >/dev/null 2>&1 )
[ -s "$scratch/own.txt" ] || fail "The check couldn't trace the program just now. Press Check again."

# The row with the most calls: "name calls".
top() { awk 'NF >= 5 && $4 ~ /^[0-9]+$/ && $NF != "total" && $1 ~ /^[0-9.]+$/ { if ($4 > best) { best = $4; name = $NF } } END { print name, best }' "$1"; }
read -r want_name want_calls < <(top "$scratch/own.txt")
read -r got_name got_calls < <(top "$summary")

[ -n "$got_name" ] || fail "There are no system call rows in summary.txt."
if [ "$got_name" != "$want_name" ]; then
    fail "In summary.txt the system call with the most calls is $got_name, but that isn't what pf-crunch does most. Sort by calls (strace -c -S calls) and trace the program in the bin folder."
fi
ok=$(awk -v g="$got_calls" -v w="$want_calls" 'BEGIN { d = g - w; if (d < 0) d = -d; print (d <= w * 0.05) ? "yes" : "no" }')
[ "$ok" = yes ] || fail "The top call matches, but $got_calls calls doesn't fit this program (it makes about $want_calls). Is the summary from a different program or a partial run?"
pass "Right: $got_name dominates, with about $got_calls calls. A program whose time goes into one system call shows it immediately in strace -c."
