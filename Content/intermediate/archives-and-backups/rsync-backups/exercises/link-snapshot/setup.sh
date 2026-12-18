set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace rsync-backups
ws=$LEARNER_HOME/lessons/rsync-backups

if [ ! -d "$ws/snapshots/day1" ]; then
    rm -rf -- "$ws/data" "$ws/snapshots"
    runuser -u learner -- bash -c '
        cd "$1"
        mkdir -p data/photos snapshots
        printf "Remember the milk.\n" > data/notes.txt
        printf "1. Write the backup script.\n" > data/todo.txt
        printf "A picture of a cat.\n" > data/photos/cat.txt
        find data -type f -exec touch -d "2026-03-01 09:00" {} +
        rsync -a data/ snapshots/day1/
        printf "1. Write the backup script.\n2. Test a restore.\n" > data/todo.txt
        touch -d "2026-03-02 09:00" data/todo.txt
    ' _ "$ws"
fi
