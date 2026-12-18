set -euo pipefail
# Undo everything the strace exercises change outside the workspace:
# the configuration directory the learner creates under /etc, any listener on the exercise's port,
# and the records that remember the random values.
if [ -f /var/lib/linuxcourse/pf-strace-port ]; then
    port=$(cat /var/lib/linuxcourse/pf-strace-port)
    # Only the learner's own sockets can be inspected (root lacks CAP_SYS_PTRACE), so ask as the learner.
    for pid in $( { runuser -u learner -- ss -H -ltnp "sport = :$port"; ss -H -ltnp "sport = :$port"; } 2>/dev/null | grep -o 'pid=[0-9]*' | cut -d= -f2 | sort -u); do
        kill -KILL "$pid" 2>/dev/null || true
    done
fi
rm -rf /etc/pf-strace-cfg-*
rm -f /var/lib/linuxcourse/pf-strace-cfg /var/lib/linuxcourse/pf-strace-port
sleep 0.3
