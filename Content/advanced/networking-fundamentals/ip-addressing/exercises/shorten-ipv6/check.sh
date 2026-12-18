set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/ip-addressing
record=/var/lib/linuxcourse/networking-fundamentals/ip-addressing-ipv6

[ -f "$record" ] || fail "The exercise isn't set up. Use Reset Lesson to draw an address."
[ -f "$ws/short.txt" ] || fail "There's no short.txt in ~/lessons/ip-addressing yet."

full=$(cat "$record")
got=$(tr -d ' \t\r' < "$ws/short.txt" | awk '!d && NF { print; d = 1 }')
[ -n "$got" ] || fail "short.txt is empty. Write the canonical form of the address in ipv6.txt."

# Python's ipaddress module prints the RFC 5952 canonical form.
verdict=$(python3 -I - "$full" "$got" <<'PY'
import ipaddress, sys
want = ipaddress.IPv6Address(sys.argv[1])
try:
    got = ipaddress.IPv6Address(sys.argv[2])
except ValueError:
    print("invalid")
    sys.exit()
if got != want:
    print("different")
elif sys.argv[2] == want.compressed:
    print("canonical")
elif sys.argv[2].lower() == want.compressed:
    print("uppercase")
elif "::" not in sys.argv[2]:
    print("nocompress")
elif len(sys.argv[2]) < len(want.compressed):
    print("single")
else:
    print("notshortest")
PY
)
case $verdict in
    canonical) pass "That's the canonical RFC 5952 form: no leading zeros, and :: in place of the longest run of zero groups." ;;
    invalid) fail "\"$got\" isn't a valid IPv6 address. Did :: appear twice, or a group get more than four digits?" ;;
    different) fail "\"$got\" is a valid IPv6 address, but not the same one as in ipv6.txt. Count the groups that :: replaces again." ;;
    uppercase) fail "Same address, but the canonical form writes hex digits in lowercase." ;;
    nocompress) fail "Same address, but it can be shorter: replace a run of zero groups with ::." ;;
    single) fail "Same address, but :: replaces a single zero group, which RFC 5952 forbids: write that group as 0 and use :: only for a run of two or more." ;;
    *) fail "Same address, but not the canonical form. Drop every leading zero, and use :: for the longest run of zero groups (the first one if two tie)." ;;
esac
