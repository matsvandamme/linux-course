set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
img=$LEARNER_HOME/lessons/disk-images/vm-disk.img

[ -f "$img" ] || fail "There's no ~/lessons/disk-images/vm-disk.img yet."
size=$(stat -c %s "$img")
used=$(( $(stat -c %b "$img") * $(stat -c %B "$img") ))
if [ "$size" != 1073741824 ]; then
    [ "$size" = 1000000000 ] && fail "vm-disk.img is 1,000,000,000 bytes: that's 1 GB, not 1 GiB. Use the binary unit G, which means 1024 × 1024 × 1024."
    fail "vm-disk.img is $size bytes, but 1 GiB is 1073741824 bytes."
fi
[ "$used" -le 1048576 ] || fail "vm-disk.img has the right size, but it really occupies $(( used / 1048576 )) MiB on disk. Remove it and make a sparse file instead, which allocates nothing."
pass "vm-disk.img is 1 GiB long but occupies $(( used / 1024 )) KiB. Compare ls -l with du -h to see both numbers."
