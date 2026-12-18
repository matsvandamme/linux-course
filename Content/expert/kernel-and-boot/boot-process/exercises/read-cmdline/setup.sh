set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace boot-process
ws=/home/learner/lessons/boot-process
rec=/var/lib/linuxcourse/kb-boot-cmdline

install -d -m 755 /var/lib/linuxcourse
if [ ! -s "$rec" ] || [ ! -s "$ws/cmdline.txt" ]; then
    uuid=$(cat /proc/sys/kernel/random/uuid)
    kver="6.8.0-$((RANDOM % 40 + 20))-generic"
    mode=ro; [ $((RANDOM % 2)) -eq 0 ] || mode=rw
    inits=(/sbin/init /usr/lib/systemd/systemd /bin/bash)
    units=(rescue.target emergency.target multi-user.target)
    init=none; unit=default
    words=("BOOT_IMAGE=/boot/vmlinuz-$kver" "root=UUID=$uuid" "$mode" quiet splash)
    if [ $((RANDOM % 2)) -eq 0 ]; then
        init=${inits[$((RANDOM % 3))]}
        words+=("init=$init")
    fi
    if [ $((RANDOM % 3)) -ne 0 ]; then
        unit=${units[$((RANDOM % 3))]}
        words+=("systemd.unit=$unit")
    fi
    words+=(console=tty0 vt.handoff=7)
    printf '%s ' "${words[@]}" | sed 's/ $//' > "$ws/cmdline.txt"
    echo >> "$ws/cmdline.txt"
    chown learner:learner "$ws/cmdline.txt"
    {
        echo "kernel: $kver"
        echo "root: UUID=$uuid"
        echo "root-mode: $mode"
        echo "init: $init"
        echo "unit: $unit"
    } > "$rec"
    chmod 600 "$rec"
fi
