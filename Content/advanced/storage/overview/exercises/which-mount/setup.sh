set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace overview
ws=$LEARNER_HOME/lessons/overview
record=/var/lib/linuxcourse/storage-overview-path

# Keep an existing question (setup must be idempotent).
if [ -f "$record" ] && [ -f "$ws/question.txt" ]; then
    exit 0
fi
paths=(
    /proc/sys/kernel/hostname
    /dev/shm
    /sys/fs/cgroup/cgroup.controllers
    /usr/share/doc/bash
    /dev/pts/ptmx
    /proc/self/status
    /etc/hostname
    /sys/kernel
    /home/learner/lessons/overview
)
path=${paths[$(( RANDOM % ${#paths[@]} ))]}
install -d -m 700 /var/lib/linuxcourse
printf '%s\n' "$path" > "$record"
chmod 600 "$record"
printf '%s\n' "$path" > "$ws/question.txt"
chown learner:learner "$ws/question.txt"
