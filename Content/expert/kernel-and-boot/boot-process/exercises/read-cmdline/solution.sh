set -euo pipefail
ws=/home/learner/lessons/boot-process
line=$(cat "$ws/cmdline.txt")
word() { tr ' ' '\n' <<< "$line" | sed -n "s/^$1=//p" | head -n 1; }
kernel=$(word BOOT_IMAGE); kernel=${kernel#/boot/vmlinuz-}
mode=rw; tr ' ' '\n' <<< "$line" | grep -x ro >/dev/null && mode=ro
init=$(word init); unit=$(word systemd.unit)
{
    echo "kernel: $kernel"
    echo "root: $(word root)"
    echo "root-mode: $mode"
    echo "init: ${init:-none}"
    echo "unit: ${unit:-default}"
} > "$ws/answers.txt"
