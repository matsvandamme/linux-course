set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace boot-process
ws=/home/learner/lessons/boot-process
rec=/var/lib/linuxcourse/kb-boot-grub

install -d -m 755 /var/lib/linuxcourse
if [ ! -s "$rec" ] || [ ! -s "$ws/grub" ] || [ ! -s "$ws/task.txt" ]; then
    secs=$((RANDOM % 8 + 3))
    units=(rescue.target emergency.target multi-user.target)
    unit=${units[$((RANDOM % 3))]}
    cat > "$ws/grub" <<'TXT'
# If you change this file, run 'update-grub' afterwards to update /boot/grub/grub.cfg.
# For full documentation of the options in this file, see:
#   info -f grub -n 'Simple configuration'

GRUB_DEFAULT=0
GRUB_TIMEOUT_STYLE=hidden
GRUB_TIMEOUT=0
GRUB_DISTRIBUTOR=`( . /etc/os-release && echo ${NAME} )`
GRUB_CMDLINE_LINUX_DEFAULT="quiet splash"
GRUB_CMDLINE_LINUX=""

# Uncomment to disable generation of recovery mode menu entries
#GRUB_DISABLE_RECOVERY="true"
TXT
    cat > "$ws/task.txt" <<TXT
Edit the file "grub" in this folder (it plays the part of /etc/default/grub) so that:

1. GRUB shows its menu and waits $secs seconds before booting the default entry.
2. The default menu entry no longer passes "quiet" or "splash",
   and does pass console=ttyS0,115200 and systemd.unit=$unit.

Keep the file valid shell syntax.
TXT
    chown learner:learner "$ws/grub" "$ws/task.txt"
    printf 'secs=%s\nunit=%s\n' "$secs" "$unit" > "$rec"
    chmod 600 "$rec"
fi
