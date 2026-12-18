set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace filesystem-internals
f=$LEARNER_HOME/lessons/filesystem-internals/budget.ods
if [ ! -f "$f" ]; then
    printf 'This stands in for a spreadsheet.\n' > "$f"
    chown learner:learner "$f"
    setfattr -n user.status -v draft "$f"
fi
