set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
record=/var/lib/linuxcourse/systemd-units-mystery
answer_file=$LEARNER_HOME/lessons/units/whisper.txt

[ -f "$record" ] || fail "The mystery service isn't set up. Use Reset Lesson to create it."
unit=$(cat "$record")
systemctl is-active --quiet "$unit" || fail "The sd-whisper process isn't running any more. Use Reset Lesson to start it again."
[ -f "$answer_file" ] || fail "There's no ~/lessons/units/whisper.txt yet."
answer=$(tr -d '[:space:]' < "$answer_file")
[ -n "$answer" ] || fail "whisper.txt is empty. Write the unit's name into it."
case $answer in *.*) ;; *) answer=$answer.service ;; esac
[ "$answer" = "$unit" ] && pass "Right: sd-whisper runs inside $unit. Every process belongs to exactly one unit's control group."
case $answer in
    init.scope) fail "init.scope holds processes systemd didn't start itself, such as your terminal. Look up the sd-whisper process, not your shell." ;;
    *.scope|*.slice) fail "$answer is a scope or slice, not the service that started sd-whisper. Ask systemctl status about sd-whisper's PID." ;;
esac
fail "\"$answer\" isn't the unit that runs sd-whisper. Find its PID with pgrep, then ask systemctl status about that PID."
