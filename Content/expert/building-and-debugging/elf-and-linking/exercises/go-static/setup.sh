set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace elf-and-linking
ws=$LEARNER_HOME/lessons/elf-and-linking
[ -f "$ws/static/greeter.c" ] && exit 0
word=$(printf 'amber\nbasalt\ncedar\ndune\nflint\ngranite\nlichen\nonyx\n' | shuf -n 1)
install -d -o learner -g learner "$ws/static"
cat > "$ws/static/greeter.c" <<C
#include <stdio.h>

int main(void) {
    printf("static or dynamic, I am $word\\n");
    return 0;
}
C
chown -R learner:learner "$ws/static"
