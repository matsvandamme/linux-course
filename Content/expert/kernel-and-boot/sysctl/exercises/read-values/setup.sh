set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace sysctl
ws=/home/learner/lessons/sysctl
rec=/var/lib/linuxcourse/kb-sysctl-params

install -d -m 755 /var/lib/linuxcourse
if [ ! -s "$rec" ] || [ ! -s "$ws/params.txt" ]; then
    # Three stable, readable parameters, written in different notations (dots and slashes).
    pool=(vm.swappiness kernel.pid_max vm.max_map_count fs.file-max kernel.threads-max net.core.somaxconn
          net.ipv4.ip_local_port_range kernel.randomize_va_space vm.dirty_ratio vm.vfs_cache_pressure kernel.ostype)
    mapfile -t pick < <(printf '%s\n' "${pool[@]}" | shuf -n 3)
    printf '%s\n' "${pick[@]}" > "$rec"
    chmod 600 "$rec"
    {
        echo "${pick[0]}"
        echo "${pick[1]//./\/}"
        echo "${pick[2]}"
    } > "$ws/params.txt"
    chown learner:learner "$ws/params.txt"
fi
