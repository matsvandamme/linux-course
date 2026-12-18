set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace chmod

f=$LEARNER_HOME/lessons/chmod/diary.txt
[ -f "$f" ] && exit 0   # keep the learner's work if setup runs again
printf 'Dear diary,\nToday I learned that permissions are just nine bits.\n' > "$f"
chown learner:learner "$f"
chmod 666 "$f"
