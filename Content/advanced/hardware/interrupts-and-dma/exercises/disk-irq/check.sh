set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
answer_file=$LEARNER_HOME/lessons/interrupts-and-dma/disk-irq

[ -e /sys/block/vda/device ] || fail "This machine has no disk called vda, so this exercise can't be checked here."
virtio=$(basename "$(readlink -f /sys/block/vda/device)")
truth=()
# One grep over every actions file: a handler name equal to the device, or starting with "<device>-".
for file in $(grep -l -E "(^|,)${virtio}(-[^,]*)?(,|\$)" /sys/kernel/irq/*/actions 2>/dev/null); do
    truth+=("$(basename "$(dirname "$file")")")
done
[ ${#truth[@]} -gt 0 ] || fail "No IRQ on this machine lists $virtio in its actions, so this exercise can't be checked here."

[ -f "$answer_file" ] || fail "There's no file called disk-irq in ~/lessons/interrupts-and-dma yet."
answer=$(tr -d '[:space:]' < "$answer_file")
[ -n "$answer" ] || fail "disk-irq is empty. Write an IRQ number into it."
for irq in "${truth[@]}"; do
    [ "$answer" = "$irq" ] && pass "Right: IRQ $irq belongs to $virtio, the virtio device behind vda. Its counter grows every time the disk finishes a request."
done
if [ -r "/sys/kernel/irq/$answer/actions" ]; then
    fail "IRQ $answer is handled by \"$(cat "/sys/kernel/irq/$answer/actions")\", not by vda's virtio device. First find vda's parent device, then look for its name in the actions files."
fi
fail "There's no IRQ $answer in /sys/kernel/irq. First find vda's parent device, then look for its name in the actions files."
