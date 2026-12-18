set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace container-is-a-process
rec=/var/lib/linuxcourse/containers
install -d -m 700 /var/lib/linuxcourse "$rec"
# Three capabilities from Docker's default set and three from outside it, in random order.
if [ ! -s "$rec/cap-list" ]; then
    inside=(cap_chown cap_kill cap_mknod cap_net_raw cap_setuid cap_sys_chroot cap_net_bind_service cap_audit_write)
    outside=(cap_sys_admin cap_net_admin cap_sys_time cap_sys_ptrace cap_sys_module cap_sys_nice cap_bpf cap_syslog)
    {
        printf '%s\n' "${inside[@]}" | shuf -n 3
        printf '%s\n' "${outside[@]}" | shuf -n 3
    } | shuf > "$rec/cap-list"
    chmod 600 "$rec/cap-list"
fi
install -o learner -g learner -m 644 "$rec/cap-list" "$WORKSPACE/caps.txt"
