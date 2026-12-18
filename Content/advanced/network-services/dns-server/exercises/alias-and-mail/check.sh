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
mail=$(ask mail.lab.test A)
[ "$mail" = 10.0.0.25 ] || fail "mail.lab.test should be 10.0.0.25, but your server answers \"$(tr '\n' ' ' <<<"$mail")\". Add a host-record for it and restart dnsmasq."
mx=$(ask lab.test MX)
[ -n "$mx" ] || fail "lab.test has no MX record yet. dnsmasq's option for it is mx-host=."
[ "$mx" = "10 mail.lab.test." ] || fail "lab.test's MX answer is \"$(tr '\n' ' ' <<<"$mx")\", not \"10 mail.lab.test.\". Check the order: mx-host=domain,target,preference."
cname=$(dig @127.0.0.1 -p 5353 +time=2 +tries=1 +noall +answer shop.lab.test A 2>/dev/null | awk '$4 == "CNAME" { print $5 }')
[ "$cname" = www.lab.test. ] || fail "shop.lab.test should be a CNAME for www.lab.test, but no such CNAME comes back. Add cname=shop.lab.test,www.lab.test and restart dnsmasq."
a=$(ask shop.lab.test A | tail -n 1)
[ "$a" = 10.0.0.80 ] || fail "shop.lab.test is a CNAME for www.lab.test, but no address follows it. dnsmasq only resolves CNAME targets it knows from host-record (or /etc/hosts), not from address=."
pass "shop.lab.test points at www.lab.test, and mail for lab.test goes to mail.lab.test (10.0.0.25), preference 10."
