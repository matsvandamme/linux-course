set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace cgroup-create
rec=/var/lib/linuxcourse/namespaces-and-cgroups
install -d -m 700 /var/lib/linuxcourse "$rec"
if [ ! -s "$rec/cgroup-create-cpu" ]; then
    quotas=(10000 15000 20000 30000)
    printf 'cgroup=nc-burn-%s\ncpu.max=%s 100000\n' "$(( 100 + RANDOM % 900 ))" "${quotas[$(( RANDOM % ${#quotas[@]} ))]}" > "$rec/cgroup-create-cpu"
    chmod 600 "$rec/cgroup-create-cpu"
fi
install -o learner -g learner -m 644 "$rec/cgroup-create-cpu" "$WORKSPACE/cpu-task.txt"
