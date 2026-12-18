set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/analysis
log=$ws/access.log
answer=$ws/noisy-client.txt

[ -s "$log" ] || fail "access.log is missing or empty. Use Reset Lesson to fetch a new one from the peer."
[ -f "$answer" ] || fail "There's no ~/lessons/analysis/noisy-client.txt yet."
given=$(awk 'NF { print $NF; exit }' "$answer")
[ -n "$given" ] || fail "noisy-client.txt is empty. Write the IP address into it."

# The check's own count of 4xx responses (field 9) per client address (field 1).
errors=$(awk '$9 ~ /^4[0-9][0-9]$/ { n[$1]++ } END { for (ip in n) print n[ip], ip }' "$log" | sort -rn)
top=$(awk 'NR == 1 { print $1 }' <<<"$errors")
mine=$(awk -v ip="$given" '$2 == ip { print $1 }' <<<"$errors")
[ -n "$mine" ] && [ "$mine" -eq "$top" ] && pass "Right: $given received $top responses in the 4xx range. Look at the paths it asked for: that's a scanner probing for weak spots."
grep -E "^$(sed 's/\./\\./g' <<<"$given") " "$log" >/dev/null || fail "$given doesn't appear as a client address in access.log. The client address is field 1."
[ -n "$mine" ] && fail "$given received $mine responses in the 4xx range, but another client received more. Filter on the status code (field 9) first."
fail "$given received no 4xx responses at all. Filter on the status code (field 9), then count field 1."
