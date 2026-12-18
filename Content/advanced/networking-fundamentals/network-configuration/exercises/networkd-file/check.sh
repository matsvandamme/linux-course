set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
record=/var/lib/linuxcourse/networking-fundamentals/network-configuration-request
file=/etc/systemd/network/50-nf-lab.network

[ -f "$record" ] || fail "The exercise isn't set up. Use Reset Lesson to draw a request."
field() { awk -F': *' -v k="$1" '$1 == k { print $2 }' "$record"; }
iface=$(field Interface); addr=$(field Address); gw=$(field Gateway); dns=$(field 'DNS server')

if [ ! -f "$file" ]; then
    other=$(find /etc/systemd/network -maxdepth 1 -type f -printf '%f\n' 2>/dev/null | awk 'NR == 1')
    [ -n "$other" ] && fail "There's no 50-nf-lab.network, but there is $other in /etc/systemd/network. The name must be exactly 50-nf-lab.network: networkd ignores other extensions."
    fail "There's no /etc/systemd/network/50-nf-lab.network yet."
fi

# Parse the file the way systemd does: [Section] headers, Key=value lines with whitespace
# around "=" ignored, "#" and ";" comments, case-sensitive names. Output: section<TAB>key<TAB>value.
parsed=$(awk '
    { sub(/\r$/, ""); sub(/^[ \t]+/, ""); sub(/[ \t]+$/, "") }
    $0 == "" || /^[#;]/ { next }
    /^\[.*\]$/ { section = substr($0, 2, length($0) - 2); print "S\t" section; next }
    index($0, "=") {
        key = substr($0, 1, index($0, "=") - 1); value = substr($0, index($0, "=") + 1)
        sub(/[ \t]+$/, "", key); sub(/^[ \t]+/, "", value)
        print "K\t" section "\t" key "\t" value; next
    }
    { print "X\t" $0 }
' "$file")

bad=$(printf '%s\n' "$parsed" | awk -F'\t' '!d && $1 == "X" { print $2; d = 1 }')
[ -n "$bad" ] && fail "This line isn't a [Section] or Key=value line: \"$bad\"."
for s in $(printf '%s\n' "$parsed" | awk -F'\t' '$1 == "S" { print $2 }'); do
    case $s in
        Match|Network|Address|Route|Link|DHCPv4) ;;
        match|MATCH|network|NETWORK|address|route) fail "Section [$s] is ignored: section names are case-sensitive." ;;
        *) fail "networkd doesn't know a [$s] section. You need [Match] and [Network]." ;;
    esac
done
orphan=$(printf '%s\n' "$parsed" | awk -F'\t' '!d && $1 == "K" && $2 == "" { print $3; d = 1 }')
[ -n "$orphan" ] && fail "$orphan= appears before any [Section] header."
wrongcase=$(printf '%s\n' "$parsed" | awk -F'\t' '!d && $1 == "K" && ($2 == "Match" || $2 == "Network") && $3 ~ /^(name|address|gateway|dns|Dns|ADDRESS|GATEWAY|NAME)$/ { print $3; d = 1 }')
[ -n "$wrongcase" ] && fail "$wrongcase= is ignored: key names are case-sensitive, as in Name=, Address=, Gateway= and DNS=."

values() { printf '%s\n' "$parsed" | awk -F'\t' -v s="$1" -v k="$2" '$1 == "K" && $2 == s && $3 == k { print $4 }'; }

# [Match] Name= is a whitespace-separated list of shell globs.
matched=no
set -f   # the patterns are globs for networkd, not for this shell
for pattern in $(values Match Name); do
    # shellcheck disable=SC2053
    [[ $iface == $pattern ]] && { matched=yes; break; }
done
set +f
if [ "$matched" = no ]; then
    [ -z "$(values Match Name)" ] && fail "The [Match] section needs Name= with the interface from request.txt."
    fail "[Match] Name= doesn't match $iface, the interface in request.txt."
fi

addrs=$( { values Network Address; values Address Address; } | tr -d ' ')
printf '%s\n' "$addrs" | grep -xF -- "$addr" > /dev/null || {
    printf '%s\n' "$addrs" | grep -xF -- "${addr%/*}" > /dev/null && fail "Address= needs the prefix length too: ${addr%/*} alone doesn't say how big the network is."
    fail "No Address= in [Network] gives the address from request.txt, with its prefix."
}

gws=$( { values Network Gateway
         printf '%s\n' "$parsed" | awk -F'\t' '
             $1 == "S" { if (sec == "Route" && (dst == "" || dst == "0.0.0.0/0") && g != "") print g; sec = $2; g = ""; dst = "" }
             $1 == "K" && $2 == "Route" && $3 == "Gateway" { g = $4 }
             $1 == "K" && $2 == "Route" && $3 == "Destination" { dst = $4 }
             END { if (sec == "Route" && (dst == "" || dst == "0.0.0.0/0") && g != "") print g }'
       } | tr -d ' ')
printf '%s\n' "$gws" | grep -xF -- "$gw" > /dev/null || fail "The address and interface are right. Now add the gateway from request.txt with Gateway= in [Network]."

dnss=$(values Network DNS | tr ' \t' '\n\n' | awk 'NF')
printf '%s\n' "$dnss" | grep -xF -- "$dns" > /dev/null || fail "Almost there: [Network] still needs DNS= with the DNS server from request.txt."

pass "50-nf-lab.network would give $iface the address $addr, a default route via $gw and DNS server $dns."
