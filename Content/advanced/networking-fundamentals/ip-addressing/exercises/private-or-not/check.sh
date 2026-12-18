set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/ip-addressing
record=/var/lib/linuxcourse/networking-fundamentals/ip-addressing-addresses

[ -f "$record" ] || fail "The exercise isn't set up. Use Reset Lesson to draw a list of addresses."
[ -f "$ws/private.txt" ] || fail "There's no private.txt in ~/lessons/ip-addressing yet."

is_private() {
    awk -F. -v a="$1" 'BEGIN { split(a, o, "."); exit !(o[1] == 10 || (o[1] == 172 && o[2] >= 16 && o[2] <= 31) || (o[1] == 192 && o[2] == 168)) }'
}
why_not() {
    case $1 in
        100.*) echo "$1 is in 100.64.0.0/10, the ISP's shared CGNAT space, which RFC 6598 keeps separate from RFC 1918" ;;
        169.254.*) echo "$1 is link-local (169.254.0.0/16), not RFC 1918 private space" ;;
        127.*) echo "$1 is loopback (127.0.0.0/8), not RFC 1918 private space" ;;
        172.*) echo "$1 is outside 172.16.0.0/12, which only runs from 172.16 to 172.31" ;;
        *) echo "$1 isn't in any of the three RFC 1918 ranges" ;;
    esac
}

want=$(while read -r a; do is_private "$a" && echo "$a"; done < "$record" | sort -u)
got=$(tr -d ' \t\r' < "$ws/private.txt" | awk 'NF' | sort -u)

[ -n "$got" ] || fail "private.txt is empty. Write each RFC 1918 address from addresses.txt on its own line."

extra=$(comm -13 <(printf '%s\n' "$want") <(printf '%s\n' "$got") | awk 'NF')
missing=$(comm -23 <(printf '%s\n' "$want") <(printf '%s\n' "$got") | awk 'NF')

if [ -n "$extra" ]; then
    first=$(printf '%s\n' "$extra" | awk 'NR == 1')
    if grep -qxF -- "$first" "$record"; then
        fail "Not private: $(why_not "$first")."
    fi
    fail "private.txt contains \"$first\", which isn't in addresses.txt. Copy the addresses exactly, one per line."
fi
[ -n "$missing" ] && fail "Everything in private.txt is private, but $(printf '%s\n' "$missing" | wc -l) RFC 1918 address(es) from the list are missing."
pass "Exactly the RFC 1918 addresses. The look-alikes are the trap: 172.16/12 stops at 172.31, and 100.64/10 belongs to ISPs."
