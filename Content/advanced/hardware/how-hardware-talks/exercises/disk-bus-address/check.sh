set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
answer_file=$LEARNER_HOME/lessons/how-hardware-talks/disk-bus

[ -e /sys/block/vda ] || fail "This machine has no disk called vda, so this exercise can't be checked here."
# The PCI device that vda hangs off: the last domain:bus:slot.function element of its real sysfs path.
truth=$(readlink -f /sys/block/vda | tr '/' '\n' | grep -E '^[0-9a-f]{4}:[0-9a-f]{2}:[0-9a-f]{2}\.[0-7]$' | tail -n 1)
[ -n "$truth" ] || fail "vda doesn't sit on a PCI device on this machine, so this exercise can't be checked here."

[ -f "$answer_file" ] || fail "There's no file called disk-bus in ~/lessons/how-hardware-talks yet."
answer=$(tr -d '[:space:]' < "$answer_file" | tr 'A-F' 'a-f')
answer=${answer#pci@}
[ -n "$answer" ] || fail "disk-bus is empty. Write the PCI address of vda's controller into it."
short=${truth#0000:}
if [ "$answer" = "$truth" ] || [ "$answer" = "$short" ]; then
    pass "Right: vda is behind the PCI device at $truth (domain:bus:slot.function)."
fi
case $answer in
    vda|virtio*) fail "\"$answer\" names the disk or its virtio device. The exercise wants the PCI bus address, which looks like 0000:00:0X.0." ;;
esac
fail "\"$answer\" isn't the PCI address of the controller behind vda. Find the vda line in sudo lshw -businfo and the pci@ line just above it."
