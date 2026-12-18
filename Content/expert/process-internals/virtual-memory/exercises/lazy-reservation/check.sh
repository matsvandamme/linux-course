set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
answer=$LEARNER_HOME/lessons/virtual-memory/reserve.txt
record=/var/lib/linuxcourse/pi-virtual-memory-reserve

[ -f "$record" ] || fail "This exercise's starting state is missing. Use Reset Lesson to set it up again."
pgrep -u "$LEARNER" -x pi-reserve >/dev/null || fail "pi-reserve isn't running any more. Use Reset Lesson to start it again."
want_reserved=$(awk -F= '$1 == "reserved" { print $2 }' "$record")
want_touched=$(awk -F= '$1 == "touched" { print $2 }' "$record")

[ -f "$answer" ] || fail "There's no ~/lessons/virtual-memory/reserve.txt yet."
value() { awk -F= -v key="$1" '{ k = $1; gsub(/[ \t]/, "", k) } k == key { v = $2; gsub(/[^0-9.]/, "", v); print v; exit }' "$answer"; }
got_reserved=$(value reserved_mib)
got_touched=$(value touched_mib)
[ -n "$got_reserved" ] || fail "reserve.txt has no reserved_mib= line with a number."
[ -n "$got_touched" ] || fail "reserve.txt has no touched_mib= line with a number."

near() { awk -v a="$1" -v b="$2" 'BEGIN { d = a - b; if (d < 0) d = -d; exit !(d <= 1) }'; }
if ! near "$got_reserved" "$want_reserved"; then
    awk -v g="$got_reserved" -v w="$want_reserved" 'BEGIN { exit !(g > w * 1000) }' &&
        fail "$got_reserved looks like kilobytes. pmap and smaps count in kB: divide by 1024 for MiB."
    fail "pi-reserve's big mapping isn't $got_reserved MiB. Find the largest anonymous mapping in pmap -x and read its Kbytes (the size)."
fi
if ! near "$got_touched" "$want_touched"; then
    awk -v g="$got_touched" -v w="$want_touched" 'BEGIN { exit !(g > w * 1000) }' &&
        fail "$got_touched looks like kilobytes. pmap and smaps count in kB: divide by 1024 for MiB."
    fail "The size is right, but $got_touched MiB isn't how much of it is resident. Read the RSS column of that mapping, not of the whole process."
fi
pass "Right: pi-reserve reserved $want_reserved MiB but only $want_touched MiB of it is in RAM. The rest is address space the kernel will back with pages only when they're touched."
