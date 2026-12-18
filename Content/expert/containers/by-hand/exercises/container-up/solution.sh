set -euo pipefail
ws=/home/learner/lessons/by-hand
r=$ws/rootfs
name=$(cat "$ws/hostname.txt")
setsid sudo unshare --pid --fork --mount --uts --ipc --net --mount-proc="$r/proc" chroot "$r" /bin/sh -c "hostname $name; exec sleep 8802" </dev/null >/dev/null 2>&1 &
for _ in $(seq 50); do
    pgrep -x -f 'sleep 8802' >/dev/null && break
    sleep 0.2
done
sleep 0.5
