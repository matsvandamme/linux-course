set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh

# The learner's processes that are runnable right now (state R), apart from short-lived tools.
busy=$(ps -u learner -o stat=,comm= | awk '$1 ~ /^R/ && $2 != "ps" { n++ } END { print n + 0 }')
load=$(cut -d ' ' -f 1 /proc/loadavg)
high=$(awk -v l="$load" 'BEGIN { print (l >= 1) ? 1 : 0 }')

if [ "$busy" -eq 0 ]; then
    [ "$high" -eq 1 ] && fail "The load is $load, but none of your processes is busy, so it isn't yours. Start the two yes commands from the lesson."
    fail "None of your processes is busy (the 1-minute load is $load). Start the two yes commands from the lesson."
fi
[ "$high" -eq 1 ] && pass "Load average $load with $busy busy process(es) of yours. Stop them with pkill yes, then watch the numbers fall."
[ "$busy" -eq 1 ] && fail "One busy process, and the 1-minute load is $load. One process alone only creeps towards 1, so start a second one."
fail "$busy busy processes, and the 1-minute load is $load so far. It's an average, so it needs time: run uptime again in a few seconds."
