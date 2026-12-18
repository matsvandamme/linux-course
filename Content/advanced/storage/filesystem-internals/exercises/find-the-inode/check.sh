set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/filesystem-internals
img=$ws/office.img

[ -f "$img" ] || fail "office.img is missing. Use Reset Lesson to recreate it."
want=$(debugfs -R 'stat /projects/plan.txt' "$img" 2>/dev/null | awk '/^Inode:/ { print $2; exit }')
[ -n "$want" ] || fail "office.img no longer contains /projects/plan.txt. Use Reset Lesson to recreate it."
[ -f "$ws/inode.txt" ] || fail "There's no inode.txt in ~/lessons/filesystem-internals yet."
got=$(awk 'NF { gsub(/[^0-9]/, ""); print; exit }' "$ws/inode.txt")
[ -n "$got" ] || fail "inode.txt doesn't contain a number."
[ "$got" = "$want" ] && pass "Inode $got it is. The name plan.txt lives in the projects directory; everything else about the file lives in inode $got."
projects=$(debugfs -R 'stat /projects' "$img" 2>/dev/null | awk '/^Inode:/ { print $2; exit }')
[ "$got" = "$projects" ] && fail "$got is the projects directory's inode. You want the file inside it, plan.txt."
fail "$got isn't plan.txt's inode number. Ask debugfs about /projects/plan.txt inside office.img."
