set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
answer_file=$LEARNER_HOME/lessons/sysfs/vda-parent

[ -e /sys/block/vda/device ] || fail "This machine has no disk called vda, so this exercise can't be checked here."
truth=$(basename "$(readlink -f /sys/block/vda/device)")
pci=$(basename "$(readlink -f /sys/block/vda/device/..)")

[ -f "$answer_file" ] || fail "There's no file called vda-parent in ~/lessons/sysfs yet."
answer=$(tr -d '[:space:]' < "$answer_file")
answer=${answer##*/}
[ -n "$answer" ] || fail "vda-parent is empty. Write the name of vda's parent device into it."
[ "$answer" = "$truth" ] && pass "Right: vda is a child of $truth, a virtio device, which in turn is a child of the PCI device $pci."
[ "$answer" = "$pci" ] && fail "$pci is a PCI device further up the chain. The exercise wants vda's direct parent, the one its device link points to."
[ "$answer" = "block" ] && fail "block is just a grouping folder in the path. Look at the device directory above it."
fail "\"$answer\" isn't vda's parent device. Follow the symlink /sys/block/vda/device with readlink."
