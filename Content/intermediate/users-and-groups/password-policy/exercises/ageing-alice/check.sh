set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh

line=$(getent shadow alice) || fail "The account alice is missing. Use Reset Lesson to bring her back."
IFS=: read -r _ _ _ min max warn _ <<< "$line"

wrong=()
[ "$min" = 1 ] || wrong+=("minimum age is ${min:-empty}, not 1")
[ "$max" = 90 ] || wrong+=("maximum age is ${max:-empty}, not 90")
[ "$warn" = 14 ] || wrong+=("warning period is ${warn:-empty}, not 14")
[ ${#wrong[@]} -eq 0 ] && pass "alice must change her password every 90 days, at most once a day, with 14 days' warning: fields 4 to 6 read 1:90:14."
[ ${#wrong[@]} -eq 3 ] && fail "alice's ageing settings haven't changed yet. sudo chage -l alice shows them."
msg=$(IFS=';'; printf '%s' "${wrong[*]}")
fail "Nearly: alice's ${msg//;/, and }."
