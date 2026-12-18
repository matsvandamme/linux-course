set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
file=$LEARNER_HOME/lessons/troubleshooting/diagnosis.txt
record=/var/lib/linuxcourse/network-tools/troubleshooting-ticket

[ -f "$record" ] || fail "The ticket isn't set up. Use Reset Lesson to get a new one."
read -r host port < "$record"
[ -f "$file" ] || fail "There's no diagnosis.txt in ~/lessons/troubleshooting yet. Read ticket.txt first."
answer=$(tr -d '[:space:]' < "$file" | tr '[:upper:]' '[:lower:]')
case $answer in
    refused|timeout) ;;
    timedout) answer=timeout ;;
    connectionrefused) answer=refused ;;
    "") fail "diagnosis.txt is empty." ;;
    *) fail "diagnosis.txt should contain a single word: refused or timeout." ;;
esac
# Measure what really happens now, so the verdict matches what the learner can observe.
result=$(timeout 15 nc -zv -w 5 "$host" "$port" 2>&1)
case $result in
    *refused*) truth=refused ;;
    *"timed out"*) truth=timeout ;;
    *) fail "The connection to $host port $port didn't fail the expected way just now. Use Reset Lesson to get a new ticket." ;;
esac
if [ "$answer" = "$truth" ]; then
    [ "$truth" = refused ] && pass "Refused: the host is up and answered at once with a TCP reset, because nothing listens on port $port. The fix is on that server: start the service, or check its port."
    pass "Timeout: nothing answered at all, so the problem is on the way: a wrong address, a host that's down, or a firewall silently dropping packets."
fi
[ "$truth" = refused ] && fail "Look again: nc's message says the connection was refused, and it fails immediately instead of waiting."
fail "Look again: nc waits and then gives up. A refusal would come back immediately."
