set -euo pipefail
printf '%s\n' firmware bootloader kernel initramfs switch-root systemd default-target > /home/learner/lessons/boot-process/order.txt
