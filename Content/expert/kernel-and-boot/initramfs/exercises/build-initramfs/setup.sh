set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace initramfs
ws=/home/learner/lessons/initramfs
rec=/var/lib/linuxcourse/kb-initramfs-banner

install -d -m 755 /var/lib/linuxcourse
if [ ! -s "$rec" ] || [ ! -s "$ws/banner.txt" ]; then
    banner="kb-ready-$(od -An -N3 -tx1 /dev/urandom | tr -d ' \n')"
    printf '%s\n' "$banner" > "$rec"
    chmod 600 "$rec"
    printf '%s\n' "$banner" > "$ws/banner.txt"
    chown learner:learner "$ws/banner.txt"
fi
