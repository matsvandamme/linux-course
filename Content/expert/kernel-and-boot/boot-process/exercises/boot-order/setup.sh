set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace boot-process
ws=/home/learner/lessons/boot-process
if [ ! -s "$ws/stages.txt" ]; then
    printf '%s\n' firmware bootloader kernel initramfs switch-root systemd default-target | shuf > "$ws/stages.txt"
    chown learner:learner "$ws/stages.txt"
fi
