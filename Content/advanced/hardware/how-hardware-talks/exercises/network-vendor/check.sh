set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
answer_file=$LEARNER_HOME/lessons/how-hardware-talks/net-vendor

# The truth, straight from sysfs: every PCI device whose class code starts 0x0200 (Ethernet controller).
truth=()
for dev in /sys/bus/pci/devices/*; do
    [ -r "$dev/class" ] || continue
    case $(cat "$dev/class") in
        0x0200*) v=$(cat "$dev/vendor"); truth+=("${v#0x}") ;;
    esac
done
[ ${#truth[@]} -gt 0 ] || fail "This machine shows no PCI Ethernet controller, so there's nothing to check here."

[ -f "$answer_file" ] || fail "There's no file called net-vendor in ~/lessons/how-hardware-talks yet."
answer=$(tr -d '[:space:]' < "$answer_file" | tr 'A-F' 'a-f')
answer=${answer#0x}
[ -n "$answer" ] || fail "net-vendor is empty. Write the four-digit vendor ID into it."
case $answer in
    *:*) fail "\"$answer\" is a vendor:device pair. Write only the vendor half, the part before the colon." ;;
esac
for v in "${truth[@]}"; do
    [ "$answer" = "$v" ] && pass "Right: vendor $v. It's the same ID the device reports in its PCI configuration space and the kernel shows in /sys/bus/pci/devices/*/vendor."
done
[ "$answer" = "0200" ] && fail "0200 is the class code (Ethernet controller), not the vendor. The vendor ID is in the vendor:device pair."
fail "\"$answer\" isn't the vendor ID of the Ethernet controller. Look at the [vendor:device] pair on its lspci -nn line."
