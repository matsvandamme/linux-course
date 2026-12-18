set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
record=/var/lib/linuxcourse/logs-journal-culprit
answer=$LEARNER_HOME/lessons/journalctl/culprit.txt

[ -s "$record" ] || fail "The sensors haven't run. Use Reset Lesson to set the exercise up again."
culprit=$(cat "$record")
[ -f "$answer" ] || fail "There's no ~/lessons/journalctl/culprit.txt yet."
given=$(awk 'NF { print $1; exit }' "$answer")
given=${given%.service}
[ -n "$given" ] || fail "culprit.txt is empty. Write the unit's name into it."
[ "$given" = "$culprit" ] && pass "Right: $culprit.service logged the crit message. All three said \"sensord\", but the _SYSTEMD_UNIT field can't be faked by the program."
case $given in
    logs-sensor-*) fail "$given.service only logged info and warning messages. Filter on priority crit and look at the unit field." ;;
    sensord) fail "sensord is the identifier all three sensors use. You need the unit's name, from the _SYSTEMD_UNIT field." ;;
esac
fail "\"$given\" isn't one of the sensor units. Their names start with logs-sensor-."
