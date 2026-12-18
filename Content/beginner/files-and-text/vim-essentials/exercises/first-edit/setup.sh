set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace vim-essentials
ws=$LEARNER_HOME/lessons/vim-essentials

if [ ! -f "$ws/todo.txt" ]; then
    printf '%s\n' 'Things to do this weekend' '- clean the bike' '- call grandma' > "$ws/todo.txt"
    chown learner:learner "$ws/todo.txt"
fi
