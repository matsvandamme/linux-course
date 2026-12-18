set -euo pipefail
cg=/sys/fs/cgroup
name=$(sed -n 's/^cgroup=//p' /home/learner/lessons/cgroup-create/pids-task.txt)
max=$(sed -n 's/^pids.max=//p' /home/learner/lessons/cgroup-create/pids-task.txt)

sudo mount -o remount,rw "$cg"
if ! grep -w pids "$cg/cgroup.subtree_control" >/dev/null; then
    sudo mkdir -p "$cg/nc-init"
    sudo sh -c 'for p in $(cat /sys/fs/cgroup/cgroup.procs); do echo $p > /sys/fs/cgroup/nc-init/cgroup.procs 2>/dev/null || true; done'
    echo "+cpu +memory +pids" | sudo tee "$cg/cgroup.subtree_control" >/dev/null
fi

sudo mkdir -p "$cg/$name"
echo "$max" | sudo tee "$cg/$name/pids.max" >/dev/null
# A process in the group tries to start far more children than the cap allows (bounded loop).
sudo sh -c "echo \$\$ > $cg/$name/cgroup.procs; perl -e 'my @k; for (1..40) { my \$p = fork(); if (!defined \$p) { last } if (!\$p) { sleep 20; exit } push @k, \$p } kill q(KILL), @k; waitpid(\$_, 0) for @k'"
