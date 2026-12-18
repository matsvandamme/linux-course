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
CONF

# dnsmasq reads its configuration only at startup: restart it.
sudo pkill -x dnsmasq || true
for _ in $(seq 50); do pgrep -x dnsmasq >/dev/null || break; sleep 0.1; done
sudo dnsmasq --conf-file="$conf"
for _ in $(seq 50); do
    [ "$(dig @127.0.0.1 -p 5353 +time=1 +tries=1 +short www.lab.test 2>/dev/null)" = '10.0.0.80' ] && exit 0
    sleep 0.2
done
exit 1
