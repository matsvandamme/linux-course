set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
f=$LEARNER_HOME/lessons/mkfs/swapfile

[ -e "$f" ] || fail "There's no swapfile in ~/lessons/mkfs yet."
[ -f "$f" ] || fail "swapfile exists but isn't a regular file."
size=$(stat -c %s "$f")
want=$(( 32 * 1024 * 1024 ))
[ "$size" -eq "$want" ] || fail "swapfile is $size bytes; it should be exactly 32 MiB ($want bytes)."
alloc=$(( $(stat -c '%b * %B' "$f") ))
[ "$alloc" -ge "$size" ] || fail "swapfile has holes: only $(( alloc / 1024 / 1024 )) MiB of it is allocated, and swapon rejects files with holes. Create it with dd, not truncate."
type=$(blkid -p -s TYPE -o value "$f" 2>/dev/null)
[ "$type" = swap ] || fail "swapfile has no swap signature yet. That's mkswap's job."
label=$(blkid -p -s LABEL -o value "$f" 2>/dev/null)
[ "$label" = spare ] || fail "The swap area's label is \"$label\"; it should be spare. mkswap takes -L."
mode=$(stat -c %a "$f")
[ "$mode" = 600 ] || fail "swapfile has mode $mode. Swap can hold anyone's memory, so only its owner may read it: chmod 600."
owner=$(stat -c %U "$f")
[ "$owner" = root ] || fail "Almost: swapfile belongs to $owner. swapon expects swap files owned by root, so hand it over with sudo chown."
pass "A 32 MiB, hole-free, root-only swap area labelled spare. On a normal system, sudo swapon would start using it."
