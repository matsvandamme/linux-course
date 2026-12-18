set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
answer_file=$LEARNER_HOME/lessons/drivers-and-modules/disk-driver

[ -e /sys/block/vda/device/driver ] || fail "This machine has no disk vda with a bound driver, so this exercise can't be checked here."
truth=$(basename "$(readlink /sys/block/vda/device/driver)")
upper=$(basename "$(readlink /sys/block/vda/device/../driver 2>/dev/null)" 2>/dev/null)

[ -f "$answer_file" ] || fail "There's no file called disk-driver in ~/lessons/drivers-and-modules yet."
answer=$(tr -d '[:space:]' < "$answer_file")
answer=${answer##*/}
[ -n "$answer" ] || fail "disk-driver is empty. Write the driver's name into it."
[ "$answer" = "$truth" ] && pass "Right: $truth drives vda's virtio device. It isn't in lsmod because it's built into this kernel."
[ -n "$upper" ] && [ "$answer" = "$upper" ] && fail "$upper drives the PCI device one level further up. The exercise wants the driver of vda's direct parent device."
fail "\"$answer\" isn't the driver bound to vda's parent device. Follow /sys/block/vda/device/driver with readlink."
