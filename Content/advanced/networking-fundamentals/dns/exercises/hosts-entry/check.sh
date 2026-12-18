set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
name=intranet.course.test

# The peer's address straight from Docker's DNS server, so /etc/hosts can't change it.
peer=$(dig +short +time=3 +tries=2 @127.0.0.11 peer A 2>/dev/null | awk '!d && /^[0-9.]+$/ { print; d = 1 }')
[ -n "$peer" ] || fail "Docker's DNS server doesn't know the peer right now. Use Reset Lesson to restart the lab."

got=$(getent ahostsv4 "$name" | awk '!d { print $1; d = 1 }')
if [ -z "$got" ]; then
    if grep -i "$name" /etc/hosts > /dev/null; then
        fail "/etc/hosts mentions $name, but getent can't find it. Each line is the address first, then the name, separated by spaces."
    fi
    fail "getent hosts $name finds nothing yet. Add a line for it to /etc/hosts."
fi
[ "$got" = "$peer" ] && pass "getent finds $name at $peer, the peer. dig @peer $name still says NXDOMAIN: dig never reads /etc/hosts."
own=$(ip -4 -o addr show scope global | awk '{ split($4, a, "/"); print a[1] }')
printf '%s\n' "$own" | grep -xF -- "$got" > /dev/null && fail "$name points at $got, which is this container. It should point at the peer: getent hosts peer shows its address."
fail "$name resolves to $got, but the peer is somewhere else. Fix the address on that line of /etc/hosts."
