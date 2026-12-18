set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
img=$LEARNER_HOME/lessons/mkfs/archive.img

[ -f "$img" ] || fail "There's no archive.img in ~/lessons/mkfs. Use Reset Lesson to get a fresh one."
type=$(blkid -p -s TYPE -o value "$img" 2>/dev/null)
[ -n "$type" ] || fail "archive.img doesn't contain a filesystem yet."
[ "$type" = ext4 ] || fail "archive.img holds a $type filesystem, not ext4."
label=$(blkid -p -s LABEL -o value "$img" 2>/dev/null)
[ -n "$label" ] || fail "The ext4 filesystem has no label. Add one with -L when you make it (or e2label afterwards)."
[ "$label" = archive ] || fail "The label is \"$label\"; it should be archive."
header=$(dumpe2fs -h "$img" 2>/dev/null)
reserved=$(awk -F: '/^Reserved block count:/ { gsub(/ /, "", $2); print $2 }' <<<"$header")
blocks=$(awk -F: '/^Block count:/ { gsub(/ /, "", $2); print $2 }' <<<"$header")
bsize=$(awk -F: '/^Block size:/ { gsub(/ /, "", $2); print $2 }' <<<"$header")
[ "$reserved" = 0 ] || fail "$reserved blocks are still reserved for root. Make the filesystem with -m 0 (or change it with tune2fs -m 0)."
[ $(( blocks * bsize )) -ge $(( 60 * 1024 * 1024 )) ] || fail "The filesystem is only $(( blocks * bsize / 1024 / 1024 )) MiB; it should fill the 64 MiB image."
pass "An ext4 filesystem labelled archive, with every block available to ordinary users."
