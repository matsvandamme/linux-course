set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/comparing-files

[ -f "$ws/firmware-a.bin" ] && [ -f "$ws/firmware-b.bin" ] || fail "The firmware images are missing. Use Reset Lesson to bring them back."
want=$(cmp "$ws/firmware-a.bin" "$ws/firmware-b.bin" 2>/dev/null | sed -n 's/.*differ: byte \([0-9]*\),.*/\1/p')
[ -n "$want" ] || fail "The two firmware images are identical now. Use Reset Lesson to restore them."
[ -e "$ws/byte-$want" ] && pass "Byte $want is the first difference. cmp stops at the first one; cmp -l lists them all."

other=$(find "$ws" -maxdepth 1 -name 'byte-*' -printf '%f\n' 2>/dev/null | head -n 1)
if [ -n "$other" ]; then
    got=${other#byte-}
    [ "$got" = "$(( want - 1 ))" ] && fail "$got is one too low: cmp counts bytes from 1, not 0. Use the number cmp prints."
    fail "$other isn't the first difference. Compare the two files with cmp, then rm $other."
fi
fail "There's no byte-N file in ~/lessons/comparing-files yet."
