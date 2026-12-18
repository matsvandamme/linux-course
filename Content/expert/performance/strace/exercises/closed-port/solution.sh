set -euo pipefail
prog=/home/learner/lessons/strace/bin/pf-fetch
trace=$(strace -e trace=connect "$prog" 2>&1 || true)
port=$(printf '%s\n' "$trace" | awk 'match($0, /sin_port=htons\([0-9]+\)/) { s = substr($0, RSTART, RLENGTH); gsub(/[^0-9]/, "", s); print s; exit }')
[ -n "$port" ]
# A listener that survives the end of this script and accepts any number of connections.
setsid nc -lk 127.0.0.1 "$port" </dev/null >/dev/null 2>&1 &
sleep 1
