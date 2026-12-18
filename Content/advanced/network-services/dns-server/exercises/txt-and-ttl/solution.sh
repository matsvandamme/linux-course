set -euo pipefail
conf=/home/learner/lessons/dns-server/lab.conf
cat > "$conf" <<'CONF'
port=5353
listen-address=127.0.0.1
bind-interfaces
no-resolv
no-hosts
local=/lab.test/
host-record=router.lab.test,10.0.0.1
host-record=www.lab.test,10.0.0.80
host-record=mail.lab.test,10.0.0.25
cname=shop.lab.test,www.lab.test
mx-host=lab.test,mail.lab.test,10
txt-record=lab.test,"v=spf1 mx -all"
local-ttl=300
CONF

# dnsmasq reads its configuration only at startup: restart it.
sudo pkill -x dnsmasq || true
for _ in $(seq 50); do pgrep -x dnsmasq >/dev/null || break; sleep 0.1; done
sudo dnsmasq --conf-file="$conf"
for _ in $(seq 50); do
    [ "$(dig @127.0.0.1 -p 5353 +time=1 +tries=1 +short lab.test TXT 2>/dev/null)" = '"v=spf1 mx -all"' ] && exit 0
    sleep 0.2
done
exit 1
