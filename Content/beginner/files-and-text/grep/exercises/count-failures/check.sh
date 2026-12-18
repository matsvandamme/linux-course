set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/grep

[ -f "$ws/auth.log" ] || fail "auth.log is missing. Use Reset Lesson to bring it back."
want=$(awk '/Failed password/ { n++ } END { print n + 0 }' "$ws/auth.log")
[ -e "$ws/failed-$want" ] && pass "$want failed logins. On a real server, a number like that is why people install fail2ban."

everything_failed=$(awk '/[Ff]ail/ { n++ } END { print n + 0 }' "$ws/auth.log")
other=$(find "$ws" -maxdepth 1 -name 'failed-*' -printf '%f\n' 2>/dev/null | head -n 1)
if [ -n "$other" ]; then
    got=${other#failed-}
    [ "$got" = "$everything_failed" ] && [ "$got" != "$want" ] && fail "$got counts every line with 'fail' in it, including the pam_unix authentication failure lines. Search for the exact phrase Failed password, in quotes."
    fail "$other isn't the right count. Run grep -c 'Failed password' on auth.log, then rm the wrong file."
fi
fail "There's no failed-N file in ~/lessons/grep yet."
