set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
answer=$LEARNER_HOME/lessons/signals-in-depth/caught.txt

pid=$(pgrep -o -u "$LEARNER" -x pi-listener)
[ -n "$pid" ] || fail "pi-listener isn't running any more. Use Reset Lesson to start it again, and read its mask without signalling it."
[ -f "$answer" ] || fail "There's no ~/lessons/signals-in-depth/caught.txt yet."

# Decode a hexadecimal signal mask into signal names, one per line, sorted.
decode() {
    local mask=$1 i
    for i in $(seq 64); do
        if (( 0x$mask >> (i - 1) & 1 )); then kill -l "$i"; fi
    done | sort
}
want=$(decode "$(awk '/^SigCgt:/ { print $2 }' "/proc/$pid/status")")

# Normalise the answer: words or numbers, with or without SIG, any case, any separators.
got=$(tr -s ' \t,;' '\n' < "$answer" | tr -d '\r' | while read -r word; do
    [ -n "$word" ] || continue
    word=${word^^}; word=${word#SIG}
    if [[ $word =~ ^[0-9]+$ ]]; then kill -l "$word" 2>/dev/null || echo "?$word"; else echo "$word"; fi
done | sort -u)

[ -n "$got" ] || fail "caught.txt is empty. Write one signal name per line."
[ "$got" = "$want" ] && pass "Exactly right: pi-listener catches $(echo $want | sed 's/ /, /g'). Those bits are set in SigCgt; the ignored and blocked ones live in SigIgn and SigBlk."

missing=$(comm -23 <(echo "$want") <(echo "$got") | wc -l)
extra=$(comm -13 <(echo "$want") <(echo "$got") | wc -l)
blk=$(decode "$(awk '/^SigBlk:/ { print $2 }' "/proc/$pid/status")")
ign=$(decode "$(awk '/^SigIgn:/ { print $2 }' "/proc/$pid/status")")
if [ "$extra" -gt 0 ] && [ -n "$(comm -12 <(echo "$got") <(printf '%s\n' $blk $ign | sort))" ]; then
    fail "Some of your signals come from SigBlk or SigIgn. Only the SigCgt line lists signals with a handler."
fi
[ "$extra" -gt 0 ] && fail "$extra of your signals aren't caught by pi-listener. Decode the SigCgt line bit by bit: bit 0 is signal 1."
fail "You're missing $missing caught signal(s). Decode every set bit of SigCgt, not just the lowest hexadecimal digit."
