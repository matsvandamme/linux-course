set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace tar
ws=$LEARNER_HOME/lessons/tar

# The small project the lesson's examples archive (rewritten on every run, so always the same).
mkdir -p "$ws/demo/project/src" "$ws/demo/project/logs"
printf '# Project\n\nNotes about the project.\n' > "$ws/demo/project/README.md"
printf '#!/bin/sh\necho "app running"\n' > "$ws/demo/project/src/app.sh"
printf 'greet() { echo hello; }\n' > "$ws/demo/project/src/lib.sh"
printf 'started\nstopped\n' > "$ws/demo/project/logs/app.log"
chmod 755 "$ws/demo/project/src/app.sh"
chmod 644 "$ws/demo/project/README.md" "$ws/demo/project/src/lib.sh" "$ws/demo/project/logs/app.log"
chown -R learner:learner "$ws/demo"

# The journal: day1.txt was archived and then deleted, so it only lives inside journal.tar.
j=$ws/journal
if [ ! -f "$j/journal.tar" ]; then
    install -d -o learner -g learner "$j"
    runuser -u learner -- bash -c '
        cd "$1"
        printf "Day 1: set up the server.\n" > day1.txt
        printf "Day 2: installed the web server.\n" > day2.txt
        tar -cf journal.tar day1.txt day2.txt
        rm day1.txt
        printf "Day 3: configured backups.\n" > day3.txt
    ' _ "$j"
fi
