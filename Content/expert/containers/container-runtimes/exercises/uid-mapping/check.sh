set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh

rec=/var/lib/linuxcourse/containers/runtimes-uid
[ -f "$rec" ] || fail "The exercise isn't set up. Use Reset Lesson to prepare it."
k=$(cat "$rec")
answer=$LEARNER_HOME/lessons/container-runtimes/mapping-answer.txt
[ -f "$answer" ] || fail "~/lessons/container-runtimes/mapping-answer.txt doesn't exist yet. Read mapping.txt for the task."

IFS=: read -r _ start count < <(grep '^learner:' /etc/subuid)
[ -n "${start:-}" ] || fail "I can't read learner's line in /etc/subuid just now. Try Check again."
want_host=$(( start + k - 1 ))
want_high=$count
got_host=$(sed -n 's/^[[:space:]]*host[[:space:]]*=[[:space:]]*//p' "$answer" | head -n 1 | tr -d '[:space:]')
got_high=$(sed -n 's/^[[:space:]]*highest[[:space:]]*=[[:space:]]*//p' "$answer" | head -n 1 | tr -d '[:space:]')
[ -n "$got_host" ] || fail "I can't find a host= line in mapping-answer.txt."
[ -n "$got_high" ] || fail "I can't find a highest= line in mapping-answer.txt."
case $got_host$got_high in *[!0-9]*) fail "Both answers must be plain numbers." ;; esac

if [ "$got_host" = "$k" ]; then
    fail "That's the uid inside the container. The question is which uid it becomes on the host, through the second line of the map."
fi
if [ "$got_host" = "$(( start + k ))" ]; then
    fail "Off by one: inside uid 1 is the *first* uid of the subordinate range, so uid $k is $(( k - 1 )) places after it."
fi
[ "$got_host" = "$want_host" ] || fail "host=$got_host isn't right. Inside uid 1 is the first uid of the range in /etc/subuid; add the offset of uid $k from 1."
if [ "$got_high" = "$(( start + count - 1 ))" ]; then
    fail "That's the highest uid on the host. The question asks for the highest uid inside the container."
fi
[ "$got_high" = "$want_high" ] || fail "highest=$got_high isn't right. The second line of the map starts at inside uid 1 and covers as many ids as the subordinate range has."
pass "Inside uid $k is host uid $want_host, and the mapping covers inside uids up to $want_high. A file owned by that uid is a stranger to you on the host."
