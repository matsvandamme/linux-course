set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/partitions

[ -f "$ws/old.img" ] || fail "old.img is missing. Use Reset Lesson to recreate it."
[ -f "$ws/new.img" ] || fail "new.img is missing. Use Reset Lesson to recreate it."
summary='.partitiontable | {label, id, parts: [.partitions[] | {start, size, type, bootable: (.bootable // false)}]}'
old=$(sfdisk -J "$ws/old.img" 2>/dev/null | jq -c "$summary") || fail "old.img's table can't be read any more. Use Reset Lesson to recreate it."
new=$(sfdisk -J "$ws/new.img" 2>/dev/null | jq -c "$summary" 2>/dev/null) || fail "new.img has no partition table yet."
[ "$old" = "$new" ] && pass "new.img now has old.img's layout, sector for sector. A dump from sfdisk -d is the backup of a partition table."

label=$(jq -r '.label' <<<"$new")
[ "$label" = dos ] || fail "new.img has a $label table, but old.img's is dos (MBR)."
n_old=$(jq '.parts | length' <<<"$old"); n_new=$(jq '.parts | length' <<<"$new")
[ "$n_old" = "$n_new" ] || fail "new.img has $n_new partition(s), old.img has $n_old. Copy the table exactly."
[ "$(jq -c .parts <<<"$old")" = "$(jq -c .parts <<<"$new")" ] || fail "The partitions differ in start, size, type or boot flag. Restore a dump of old.img rather than recreating it by hand."
fail "The partitions match, but the disk identifier doesn't. A dump includes the label-id line: keep it."
