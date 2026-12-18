set -euo pipefail
virtio=$(basename "$(readlink -f /sys/block/vda/device)")
file=$(grep -l -E "(^|,)${virtio}(-[^,]*)?(,|\$)" /sys/kernel/irq/*/actions | awk 'NR == 1')
[ -n "$file" ]
basename "$(dirname "$file")" > /home/learner/lessons/interrupts-and-dma/disk-irq
