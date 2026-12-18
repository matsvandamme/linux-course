set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh

# Ask the learner's server; prints dig's short answer (empty when there's none).
ask() { dig @127.0.0.1 -p 5353 +time=2 +tries=1 +short "$@" 2>/dev/null; }

# Fails with a friendly message when nothing answers on 127.0.0.1 port 5353.
require_server() {
    dig @127.0.0.1 -p 5353 +time=2 +tries=1 router.lab.test >/dev/null 2>&1 && return 0
    pgrep -x dnsmasq >/dev/null || fail "dnsmasq isn't running. Start it with sudo dnsmasq --conf-file=\$HOME/lessons/dns-server/lab.conf"
    fail "dnsmasq is running, but nothing answers on 127.0.0.1 port 5353. Is it running with your lab.conf? Stop it with sudo pkill -x dnsmasq and start it again."
}
require_server
a=$(ask www.lab.test A)
[ -n "$a" ] || fail "Your server has no address for www.lab.test yet. Did you restart dnsmasq after editing lab.conf? It only reads the file at startup."
[ "$a" = 10.0.0.80 ] || fail "www.lab.test answers $(tr '\n' ' ' <<<"$a")instead of 10.0.0.80."
ptr=$(ask -x 10.0.0.80)
[ "$ptr" = www.lab.test. ] || fail "www.lab.test resolves to 10.0.0.80, but the reverse lookup (dig -x 10.0.0.80) doesn't give the name back. address= only answers forward queries: use host-record=."
pass "www.lab.test is 10.0.0.80 both ways. host-record created the A record and the matching PTR in 80.0.0.10.in-addr.arpa."
