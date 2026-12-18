set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/ip-addressing
record=/var/lib/linuxcourse/networking-fundamentals/ip-addressing-cidr

[ -f "$record" ] || fail "The exercise isn't set up. Use Reset Lesson to draw a network."
cidr=$(cat "$record")
addr=${cidr%/*}
prefix=${cidr#*/}
IFS=. read -r o1 o2 o3 o4 <<< "$addr"
ip=$(( (o1 << 24) | (o2 << 16) | (o3 << 8) | o4 ))
mask=$(( (0xFFFFFFFF << (32 - prefix)) & 0xFFFFFFFF ))
net=$(( ip & mask ))
bcast=$(( net | (~mask & 0xFFFFFFFF) ))
dotted() { printf '%d.%d.%d.%d' $(( $1 >> 24 & 255 )) $(( $1 >> 16 & 255 )) $(( $1 >> 8 & 255 )) $(( $1 & 255 )); }
want_net=$(dotted "$net")
want_bcast=$(dotted "$bcast")
want_hosts=$(( (1 << (32 - prefix)) - 2 ))

[ -f "$ws/network.txt" ] || fail "There's no network.txt in ~/lessons/ip-addressing yet. Start with the network address of $cidr."
got_net=$(tr -d ' \t\r' < "$ws/network.txt" | awk 'NR == 1')
got_net=${got_net%/"$prefix"}
if [ "$got_net" != "$want_net" ]; then
    [ "$got_net" = "$want_bcast" ] && fail "network.txt holds the broadcast address (all host bits 1). The network address has all host bits 0."
    [ "$got_net" = "$addr" ] && fail "network.txt holds the address itself. Set its $(( 32 - prefix )) host bits to 0 to get the network address."
    fail "network.txt says \"$got_net\", which isn't the network address of $cidr. Work out the block size in the octet that's split, or check with ipcalc."
fi

[ -f "$ws/hosts.txt" ] || fail "The network address is right. Now write the number of usable hosts to hosts.txt."
got_hosts=$(tr -d ' \t\r,' < "$ws/hosts.txt" | awk 'NR == 1')
if [ "$got_hosts" != "$want_hosts" ]; then
    [ "$got_hosts" = "$(( want_hosts + 2 ))" ] && fail "hosts.txt counts every address in the network. Two of them can't be given to a host."
    fail "hosts.txt says \"$got_hosts\", which isn't the number of usable hosts in a /$prefix."
fi
pass "Right: $cidr is in $want_net/$prefix, which has $want_hosts usable hosts up to the broadcast address $want_bcast."
