set -euo pipefail
ws=/home/learner/lessons/troubleshooting
line=$(grep 'service at' "$ws/ticket.txt")
host=$(printf '%s\n' "$line" | sed -E 's/.*service at ([^,]+), TCP port ([0-9]+).*/\1/')
port=$(printf '%s\n' "$line" | sed -E 's/.*service at ([^,]+), TCP port ([0-9]+).*/\2/')
# nc reports the failure on stderr; -w 5 gives up after five seconds without an answer.
result=$(nc -zv -w 5 "$host" "$port" 2>&1 || true)
case $result in
    *refused*) echo refused > "$ws/diagnosis.txt" ;;
    *"timed out"*) echo timeout > "$ws/diagnosis.txt" ;;
    *) echo "unexpected: $result" >&2; exit 1 ;;
esac
