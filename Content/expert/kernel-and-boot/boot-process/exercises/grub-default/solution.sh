set -euo pipefail
ws=/home/learner/lessons/boot-process
secs=$(sed -n 's/^1\. GRUB shows its menu and waits \([0-9]*\) seconds.*/\1/p' "$ws/task.txt")
unit=$(sed -n 's/.*systemd\.unit=\([a-z.-]*\)\.$/\1/p' "$ws/task.txt")
sed -i \
    -e 's/^GRUB_TIMEOUT_STYLE=.*/GRUB_TIMEOUT_STYLE=menu/' \
    -e "s/^GRUB_TIMEOUT=.*/GRUB_TIMEOUT=$secs/" \
    -e "s/^GRUB_CMDLINE_LINUX_DEFAULT=.*/GRUB_CMDLINE_LINUX_DEFAULT=\"console=ttyS0,115200 systemd.unit=$unit\"/" \
    "$ws/grub"
