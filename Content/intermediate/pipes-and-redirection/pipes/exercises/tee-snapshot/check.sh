set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/pipes

[ -s "$ws/access.log" ] || fail "access.log is missing. Use Reset Lesson to bring it back."
expected=$(awk '{ print $1 }' "$ws/access.log" | sort -u)
count=$(printf '%s\n' "$expected" | wc -l)

[ -e "$ws/ips.txt" ] || fail "There's no ips.txt in ~/lessons/pipes yet. tee writes it while passing the data on."
if [ "$(cat "$ws/ips.txt")" != "$expected" ]; then
    if [ "$(sort -u "$ws/ips.txt")" = "$expected" ]; then
        fail "ips.txt has the right addresses, but not once each in sorted order. Use sort -u (or sort | uniq) before tee."
    fi
    fail "ips.txt should hold each distinct address from access.log once, sorted."
fi
[ -e "$ws/ip-count.txt" ] || fail "ips.txt is right. Now let the same pipeline carry on into wc -l and save the count in ip-count.txt."
got=$(tr -d ' \n' < "$ws/ip-count.txt")
[ "$got" = "$count" ] && pass "$count distinct addresses: tee saved the list and passed the same stream on to be counted."
fail "ip-count.txt contains \"$got\", but there are $count distinct addresses."
