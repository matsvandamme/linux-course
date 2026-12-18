set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
r=$LEARNER_HOME/lessons/disk-images/recovery
record=/var/lib/linuxcourse/disk-images-restore.sha256

[ -f "$record" ] || fail "The exercise isn't set up. Use Reset Lesson to build it."
[ -f "$r/disk.img" ] || fail "There's no disk.img in ~/lessons/disk-images/recovery. Restore it there from a backup."
want=$(cat "$record")
have=$(sha256sum "$r/disk.img" | cut -d ' ' -f 1)
[ "$have" = "$want" ] && pass "disk.img matches the recorded checksum, so the restore is proven, not just hoped for. Notice that the newest backup was the broken one."
size=$(stat -c %s "$r/disk.img")
[ "$size" -lt 8388608 ] && fail "disk.img is only $size bytes instead of 8 MiB: that restore stopped early. Test each backup with gzip -t before you trust it."
fail "disk.img doesn't match the checksum in SHA256SUMS yet. Restore from a backup that passes gzip -t, then confirm with sha256sum -c SHA256SUMS."
