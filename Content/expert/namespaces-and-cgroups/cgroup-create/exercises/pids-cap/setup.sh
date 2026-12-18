set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace cgroup-create
rec=/var/lib/linuxcourse/namespaces-and-cgroups
install -d -m 700 /var/lib/linuxcourse "$rec"
if [ ! -s "$rec/cgroup-create-pids" ]; then
    printf 'cgroup=nc-cap-%s\npids.max=%s\n' "$(( 100 + RANDOM % 900 ))" "$(( 3 + RANDOM % 5 ))" > "$rec/cgroup-create-pids"
    chmod 600 "$rec/cgroup-create-pids"
fi
install -o learner -g learner -m 644 "$rec/cgroup-create-pids" "$WORKSPACE/pids-task.txt"
