set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/ownership

uid=$(id -u visitor 2>/dev/null) || fail "The user visitor doesn't exist. Use Reset Lesson to create it again."
[ -e "$ws/uid-$uid" ] && pass "Right: visitor is UID $uid. To the kernel, that number is the user."

other=$(find "$ws" -maxdepth 1 -name 'uid-*' -printf '%f\n' 2>/dev/null | head -n 1)
[ "$other" = "uid-1000" ] && fail "1000 is your own UID. Ask id about visitor instead: id visitor."
[ -n "$other" ] && fail "\"$other\" isn't visitor's UID. Read the uid= part of id visitor again, then remove $other with rm."
fail "There's no uid-N file in ~/lessons/ownership yet."
