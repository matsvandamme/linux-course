set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace links
ws=$LEARNER_HOME/lessons/links

if [ ! -e "$ws/diary.txt" ]; then
    printf '%s\n' "Monday: learned that a name is not a file." "Tuesday: met the inode." > "$ws/diary.txt"
    chown learner:learner "$ws/diary.txt"
fi
