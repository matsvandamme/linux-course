set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
file=$LEARNER_HOME/lessons/troubleshooting/mtr-peer.txt

[ -f "$file" ] || fail "There's no mtr-peer.txt in ~/lessons/troubleshooting yet."
[ -s "$file" ] || fail "mtr-peer.txt is empty."
grep -q 'HOST:' "$file" && grep -q 'Loss%' "$file" \
    || fail "mtr-peer.txt doesn't look like an mtr report (no HOST: and Loss% header). Use mtr's report mode."
hops=$(grep -cE '^ *[0-9]+\.\|--' "$file")
[ "$hops" -ge 1 ] || fail "The report has no hop lines. Run mtr --report again, and give it a few cycles with -c."
first=$(grep -E '^ *1\.\|--' "$file" | head -n 1 | awk '{ print $2 }')
gateway=$(ip route show default | awk '{ print $3; exit }')
# mtr shortens long host names, so the peer's reverse-DNS name may be cut off. The gateway,
# by its address, is the sign of a trace to somewhere beyond this network.
if [ -n "$gateway" ] && [ "$first" = "$gateway" ]; then
    fail "The first hop is the gateway $gateway, so you traced a host outside this network. Run mtr --report peer."
fi
[ "$first" != "???" ] || fail "The first hop didn't answer (???). Run mtr --report peer again."
[ "$hops" -eq 1 ] || fail "The report shows $hops hops, but peer is on your own network segment. Trace peer itself."
pass "One hop, straight to peer: you share a network segment, so no router sits in between."
