set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
img=$LEARNER_HOME/lessons/mkfs/broken.img
record=/var/lib/linuxcourse/storage-mkfs-secret

[ -f "$record" ] || fail "The broken image isn't set up. Use Reset Lesson to create it."
[ -f "$img" ] || fail "broken.img is missing. Use Reset Lesson to get it back."
if ! dumpe2fs -h "$img" >/dev/null 2>&1; then
    fail "broken.img still has no valid primary superblock. Let e2fsck rebuild it from a backup."
fi
label=$(blkid -p -s LABEL -o value "$img" 2>/dev/null)
content=$(debugfs -R 'cat /secret.txt' "$img" 2>/dev/null)
if [ "$label" != vault ] || [ "$content" != "$(cat "$record")" ]; then
    fail "This isn't the original filesystem any more: secret.txt is gone. mkfs makes a new, empty filesystem. Reset the lesson and repair the image with e2fsck instead."
fi
rc=0
e2fsck -fn "$img" >/dev/null 2>&1 || rc=$?
[ "$rc" -eq 0 ] || fail "The superblock is back, but e2fsck -fn still finds problems (exit status $rc). Run a repair with -fy."
pass "Repaired: e2fsck -fn finds no errors, and secret.txt survived. The backup superblock saved the day."
