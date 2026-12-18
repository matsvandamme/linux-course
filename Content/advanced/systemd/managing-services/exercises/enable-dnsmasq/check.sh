set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh

enabled=$(systemctl is-enabled dnsmasq 2>/dev/null)
active=$(systemctl is-active dnsmasq 2>/dev/null)
[ "$enabled" = masked ] && fail "dnsmasq is masked, so nothing can start it. Unmask it first."
if [ "$enabled" = enabled ] && [ "$active" = active ]; then
    pass "dnsmasq is running now and enabled for every boot: two separate switches, flipped together by enable --now."
fi
[ "$enabled" = enabled ] && fail "dnsmasq is enabled, so it will start at the next boot, but it isn't running now ($active)."
[ "$active" = active ] && fail "dnsmasq is running now, but it's still $enabled, so it won't come back after a reboot."
fail "dnsmasq is $enabled and $active. It should be running now and start at every boot."
