set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace listing

file=$LEARNER_HOME/lessons/listing/report.txt
if [ ! -f "$file" ]; then
    printf 'Quarterly report: all systems nominal.\n' > "$file"
    chown learner:learner "$file"
fi
