set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace dns-server
conf=$LEARNER_HOME/lessons/dns-server/lab.conf

# The learner's dnsmasq configuration, with one record to start from. Kept if it exists.
if [ ! -f "$conf" ]; then
    cat > "$conf" <<'CONF'
# dnsmasq configuration for the lab.test zone ("Running a DNS server" lesson).
# Start it:   sudo dnsmasq --conf-file=$HOME/lessons/dns-server/lab.conf
# Restart it: sudo pkill -x dnsmasq, then start it again.
# (SIGHUP does not re-read this file.)

# Answer on 127.0.0.1, port 5353, and nowhere else.
port=5353
listen-address=127.0.0.1
bind-interfaces

# No upstream servers, and don't serve the names in /etc/hosts.
no-resolv
no-hosts

# lab.test is ours: never forward it, answer NXDOMAIN for unknown names.
local=/lab.test/

# Records
host-record=router.lab.test,10.0.0.1
CONF
    chown learner:learner "$conf"
fi
