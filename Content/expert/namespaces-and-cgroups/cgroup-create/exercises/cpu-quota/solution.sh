set -euo pipefail
cg=/sys/fs/cgroup
name=$(sed -n 's/^cgroup=//p' /home/learner/lessons/cgroup-create/cpu-task.txt)
max=$(sed -n 's/^cpu.max=//p' /home/learner/lessons/cgroup-create/cpu-task.txt)

# Make the cgroup tree writable and let the root cgroup hand out controllers: its own
# processes must move into a leaf first ("no internal processes").
sudo mount -o remount,rw "$cg"
if ! grep -w cpu "$cg/cgroup.subtree_control" >/dev/null; then
    sudo mkdir -p "$cg/nc-init"
    sudo sh -c 'for p in $(cat /sys/fs/cgroup/cgroup.procs); do echo $p > /sys/fs/cgroup/nc-init/cgroup.procs 2>/dev/null || true; done'
    echo "+cpu +memory +pids" | sudo tee "$cg/cgroup.subtree_control" >/dev/null
fi

sudo mkdir -p "$cg/$name"
echo "$max" | sudo tee "$cg/$name/cpu.max" >/dev/null
setsid sudo sh -c "echo \$\$ > $cg/$name/cgroup.procs; exec sh -c 'while :; do :; done'" </dev/null >/dev/null 2>&1 &
sleep 2
