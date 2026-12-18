set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace logrotate
ws=$LEARNER_HOME/lessons/logrotate

# An application log with a few lines in it, owned by the learner.
install -d -o learner -g learner "$ws/app"
if [ ! -s "$ws/app/app.log" ]; then
    for n in 1 2 3 4 5; do
        printf '2026-12-18T09:0%s:00Z app[812]: handled request %s\n' "$n" "$n"
    done > "$ws/app/app.log"
    chown learner:learner "$ws/app/app.log"
    chmod 644 "$ws/app/app.log"
fi
