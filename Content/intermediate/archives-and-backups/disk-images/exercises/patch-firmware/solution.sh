set -euo pipefail
cd /home/learner/lessons/disk-images
dd if=patch.bin of=firmware.img bs=1 seek=4096 conv=notrunc status=none
