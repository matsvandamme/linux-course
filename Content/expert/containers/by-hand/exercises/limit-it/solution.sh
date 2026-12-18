set -euo pipefail
ws=/home/learner/lessons/by-hand
r=$ws/rootfs
cg=/sys/fs/cgroup
name=$(sed -n 's/^cgroup=//p' "$ws/limits.txt")
mem=$(sed -n 's/^memory.max=//p' "$ws/limits.txt")
pids=$(sed -n 's/^pids.max=//p' "$ws/limits.txt")

sudo mount -o remount,rw "$cg"
if ! grep -w memory "$cg/cgroup.subtree_control" >/dev/null; then
    sudo mkdir -p "$cg/ct-init"
    sudo sh -c 'for p in $(cat /sys/fs/cgroup/cgroup.procs); do echo $p > /sys/fs/cgroup/ct-init/cgroup.procs 2>/dev/null || true; done'
    echo "+cpu +memory +pids" | sudo tee "$cg/cgroup.subtree_control" >/dev/null
fi
sudo mkdir -p "$cg/$name"
echo "$mem" | sudo tee "$cg/$name/memory.max" >/dev/null
echo "$pids" | sudo tee "$cg/$name/pids.max" >/dev/null
setsid sudo sh -c "echo \$\$ > $cg/$name/cgroup.procs; exec unshare --pid --fork --mount --uts --ipc --net --cgroup --mount-proc=$r/proc chroot $r /bin/sh -c 'exec sleep 8803'" </dev/null >/dev/null 2>&1 &
for _ in $(seq 50); do
    pgrep -x -f 'sleep 8803' >/dev/null && break
    sleep 0.2
done
sleep 0.5
