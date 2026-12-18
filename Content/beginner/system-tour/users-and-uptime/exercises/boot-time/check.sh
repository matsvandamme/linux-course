set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
file=$LEARNER_HOME/lessons/users-and-uptime/booted.txt

[ -d "$file" ] && fail "booted.txt is a directory. Remove it with rmdir and write the boot time into a file."
[ -f "$file" ] || fail "There's no booted.txt in ~/lessons/users-and-uptime yet."

answer=$(awk 'NF { print; exit }' "$file" | sed -e 's/^[[:space:]"'"'"']*//' -e 's/[[:space:]"'"'"']*$//')
[ -z "$answer" ] && fail "booted.txt is empty. Write the boot date and time into it."

case $answer in
    up\ *) fail "\"$answer\" says how long, not when. The exercise asks for the moment the system booted." ;;
esac

# The real boot time, asked at check time; allow a little slack for rounding and clock adjustments.
booted=$(uptime -s)
boot_epoch=$(date -d "$booted" +%s)
now=$(date +%s)
if ! answer_epoch=$(date -d "$answer" +%s 2>/dev/null); then
    fail "\"$answer\" doesn't read as a date and time. Write it the way uptime -s prints it."
fi
diff=$(( answer_epoch - boot_epoch )); diff=${diff#-}
[ "$diff" -le 120 ] && pass "Right: the kernel has been running since $booted. That's the virtual machine's boot, not your container's start."
near_now=$(( answer_epoch - now )); near_now=${near_now#-}
[ "$near_now" -le 900 ] && fail "That's about the current time. The exercise asks when the system booted."
fail "\"$answer\" isn't when this system booted. Compare it with what uptime -s prints."
