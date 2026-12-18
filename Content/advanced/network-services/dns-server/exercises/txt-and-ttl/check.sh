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
txt=$(ask lab.test TXT)
[ -n "$txt" ] || fail "lab.test has no TXT record yet. dnsmasq's option for it is txt-record=."
grep -Fx '"v=spf1 mx -all"' <<<"$txt" >/dev/null || fail "lab.test's TXT record is $txt, not \"v=spf1 mx -all\"."
ttl=$(dig @127.0.0.1 -p 5353 +time=2 +tries=1 +noall +answer www.lab.test A 2>/dev/null | awk '$4 == "A" { print $2; exit }')
[ -n "$ttl" ] || fail "The TXT record is right, but www.lab.test doesn't resolve. Keep the record from the first exercise."
[ "$ttl" = 300 ] || fail "The TXT record is right, but www.lab.test is served with a TTL of $ttl seconds, not 300. The option is local-ttl=."
pass "The SPF text is published, and resolvers may now cache your answers for 300 seconds instead of 0."
