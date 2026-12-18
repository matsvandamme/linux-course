set -euo pipefail
basename "$(readlink -f /sys/block/vda/device)" > /home/learner/lessons/sysfs/vda-parent
