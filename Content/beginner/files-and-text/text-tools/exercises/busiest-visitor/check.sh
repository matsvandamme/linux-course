set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/text-tools

[ -f "$ws/access.log" ] || fail "access.log is missing. Use Reset Lesson to bring it back."
counts=$(awk '{ n[$1]++ } END { for (ip in n) print n[ip], ip }' "$ws/access.log" | sort -k 1,1nr)
top=$(awk 'NR == 1 { print $2 }' <<< "$counts")
hits=$(awk 'NR == 1 { print $1 }' <<< "$counts")
[ -e "$ws/$top" ] && pass "$top made $hits of the 300 requests. sort | uniq -c | sort -nr is the classic 'top N' pipeline."

while read -r n ip; do
    if [ -e "$ws/$ip" ]; then
        fail "$ip made $n requests, but another address made more. Sort the counts numerically with sort -nr, then rm $ip."
    fi
done <<< "$counts"
fail "There's no file named after the busiest IP address in ~/lessons/text-tools yet."
