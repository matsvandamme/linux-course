set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace sysctl
ws=/home/learner/lessons/sysctl
rec=/var/lib/linuxcourse/kb-sysctl-scope

install -d -m 755 /var/lib/linuxcourse
if [ ! -s "$rec" ] || [ ! -s "$ws/sort-me.txt" ]; then
    # Namespaced (UTS, IPC, network) and global parameters, as named in namespaces(7) and Docker's docs.
    ns=(kernel.hostname kernel.domainname net.ipv4.ip_forward net.ipv4.ip_local_port_range net.core.somaxconn
        kernel.shmmax kernel.msgmax kernel.sem fs.mqueue.msg_max net.ipv4.tcp_syncookies kernel.shmall)
    gl=(vm.swappiness vm.max_map_count vm.overcommit_memory kernel.randomize_va_space kernel.panic kernel.sysrq
        fs.file-max kernel.core_pattern vm.dirty_ratio kernel.printk)
    printf '%s\n' "${ns[@]}" | shuf -n 3 > "$rec"
    chmod 600 "$rec"
    { cat "$rec"; printf '%s\n' "${gl[@]}" | shuf -n 3; } | shuf > "$ws/sort-me.txt"
    chown learner:learner "$ws/sort-me.txt"
fi
