set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
file=$LEARNER_HOME/lessons/troubleshooting/open-ports.txt
candidates=(21 22 25 53 80 443 8080)

[ -f "$file" ] || fail "There's no open-ports.txt in ~/lessons/troubleshooting yet."
# The truth, measured now.
open=()
for port in "${candidates[@]}"; do
    nc -z -w 3 peer "$port" 2>/dev/null && open+=("$port")
done
[ ${#open[@]} -gt 0 ] || fail "The check can't reach peer at all right now. Is the lab running? Try ping peer."
listed=$(grep -oE '[0-9]+' "$file" | sort -un)
[ -n "$listed" ] || fail "open-ports.txt has no port numbers in it."
want=$(printf '%s\n' "${open[@]}" | sort -un)
[ "$listed" = "$want" ] && pass "Right: $(echo $want | sed 's/ /, /g') are open. 22 is SSH, 53 is DNS (over TCP) and 80 is the web server."
for port in $listed; do
    if ! printf '%s\n' "$want" | grep -qx -- "$port"; then
        fail "Port $port isn't open on peer: nc gets \"Connection refused\" there. Remove it from the file."
    fi
done
fail "Some open ports are missing from open-ports.txt. Check all seven numbers with nc -zv."
