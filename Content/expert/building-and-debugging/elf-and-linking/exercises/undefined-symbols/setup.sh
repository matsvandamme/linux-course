set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace elf-and-linking
ws=$LEARNER_HOME/lessons/elf-and-linking

# 1. Sources for the walkthrough in the lesson text.
if [ ! -f "$ws/demo/prog.c" ]; then
    install -d -o learner -g learner "$ws/demo"
    cat > "$ws/demo/prog.c" <<'C'
#include <stdio.h>
#include <stdlib.h>

int initialised = 42;
int zeroed;
const int limit = 100;

static int hidden(int x) { return x + 1; }
int api(int x) { return hidden(x) + initialised; }

int main(void) {
    printf("%d %s\n", api(1), getenv("HOME"));
    return 0;
}
C
    cat > "$ws/demo/shape.c" <<'C'
int side_area(int side) { return side * side; }
C
    cat > "$ws/demo/main.c" <<'C'
#include <stdio.h>

int side_area(int side);

int main(void) {
    printf("area %d\n", side_area(6));
    return 0;
}
C
    chown -R learner:learner "$ws/demo"
fi

# 2. The exercise: an object file built from a random mix of library calls.
if [ -f "$ws/needs/plugin.o" ]; then
    exit 0
fi
rm -rf "$ws/needs"
install -d -o learner -g learner "$ws/needs"
src=$(mktemp -d)
trap 'rm -rf "$src"' EXIT
pool=(getpid getuid time rand getenv atoi puts strdup isatty sleep getcwd)
mapfile -t picked < <(printf '%s\n' "${pool[@]}" | shuf -n 4)
hooks=("bd_hook_$(printf '%04x' $((RANDOM % 65536)))" "bd_probe_$(printf '%04x' $((RANDOM % 65536)))")
{
    printf '#include <stdlib.h>\n#include <stdio.h>\n#include <string.h>\n#include <time.h>\n#include <unistd.h>\n\n'
    for h in "${hooks[@]}"; do printf 'extern int %s(int);\n' "$h"; done
    printf '\nstatic int mix(int a, int b) { return a * 31 + b; }\n\n'
    printf 'long plugin_run(const char *s, char *buf) {\n    long acc = 0;\n    (void)buf;\n'
    for fn in "${picked[@]}"; do
        case $fn in
            getpid)  echo '    acc = mix(acc, (int)getpid());' ;;
            getuid)  echo '    acc = mix(acc, (int)getuid());' ;;
            time)    echo '    acc = mix(acc, (int)time(NULL));' ;;
            rand)    echo '    acc = mix(acc, rand());' ;;
            getenv)  echo '    acc = mix(acc, getenv(s) != NULL);' ;;
            atoi)    echo '    acc = mix(acc, atoi(s));' ;;
            puts)    echo '    acc = mix(acc, puts(s));' ;;
            strdup)  echo '    acc = mix(acc, strdup(s) != NULL);' ;;
            isatty)  echo '    acc = mix(acc, isatty(atoi(s)));' ;;
            sleep)   echo '    acc = mix(acc, (int)sleep(atoi(s)));' ;;
            getcwd)  echo '    acc = mix(acc, getcwd(buf, 64) != NULL);' ;;
        esac
    done
    for h in "${hooks[@]}"; do printf '    acc = mix(acc, %s((int)acc));\n' "$h"; done
    printf '    return acc;\n}\n'
} > "$src/plugin.c"
gcc -O0 -c -o "$ws/needs/plugin.o" "$src/plugin.c"
chown -R learner:learner "$ws/needs"
