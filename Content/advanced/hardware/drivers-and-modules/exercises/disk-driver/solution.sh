set -euo pipefail
basename "$(readlink /sys/block/vda/device/driver)" > /home/learner/lessons/drivers-and-modules/disk-driver
