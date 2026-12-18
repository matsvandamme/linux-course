set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
record=/var/lib/linuxcourse/systemd-units-failed
answer_file=$LEARNER_HOME/lessons/units/failed.txt

[ -f "$record" ] || fail "The failing service isn't set up. Use Reset Lesson to create it."
read -r unit code < "$record"
# The failure isn't kept across a restart of the lab: run the job again so there's something to find.
if [ -f "/etc/systemd/system/$unit" ] && ! systemctl is-failed --quiet "$unit"; then
    systemctl start "$unit" >/dev/null 2>&1 || true
fi
[ -f "$answer_file" ] || fail "There's no ~/lessons/units/failed.txt yet."
read -r name status _ < "$answer_file"
[ -n "${name:-}" ] || fail "failed.txt is empty. Write the unit's name, a space and its exit status."
case $name in *.*) ;; *) name=$name.service ;; esac
[ "$name" = "$unit" ] || fail "\"$name\" isn't the unit that failed. systemctl --failed lists failed units."
[ -n "${status:-}" ] || fail "You found $unit. Now add its exit status after the name, on the same line."
[ "$status" = "$code" ] && pass "Yes: $unit exited with status $code. A non-zero exit status is how a program says it failed."
fail "$unit is the right unit, but $status isn't its exit status. Look for status= in the Main PID line of systemctl status $unit."
