set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/filesystem-internals
img=$ws/groups.img

[ -f "$img" ] || fail "groups.img is missing. Use Reset Lesson to recreate it."
want=$(dumpe2fs "$img" 2>/dev/null | awk '/Backup superblock at/ { sub(/,$/, "", $4); print $4; exit }')
[ -n "$want" ] || fail "groups.img has no backup superblock any more. Use Reset Lesson to recreate it."
[ -f "$ws/backup.txt" ] || fail "There's no backup.txt in ~/lessons/filesystem-internals yet."
got=$(awk 'NF { gsub(/[^0-9]/, ""); print; exit }' "$ws/backup.txt")
[ -n "$got" ] || fail "backup.txt doesn't contain a block number."
[ "$got" = "$want" ] && pass "Right: the first backup superblock is block $got, the first block of group 1. That's what e2fsck -b would need."
bsize=$(dumpe2fs -h "$img" 2>/dev/null | awk -F: '/^Block size:/ { gsub(/ /, "", $2); print $2 }')
case $got in
    8193|16384|32768) fail "$got would be right for some block sizes, but groups.img uses $bsize-byte blocks. Read its own dumpe2fs output." ;;
esac
fail "$got isn't the first backup superblock of groups.img. Look for \"Backup superblock\" in dumpe2fs's output."
