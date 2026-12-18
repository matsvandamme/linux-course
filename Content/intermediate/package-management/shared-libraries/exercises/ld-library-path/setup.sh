set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace shared-libraries
ws=$LEARNER_HOME/lessons/shared-libraries
record=/var/lib/linuxcourse/shared-libraries-token

# 1. Sources for the walkthrough in the lesson text.
if [ ! -f "$ws/demo/main.c" ]; then
    install -d -o learner -g learner "$ws/demo"
    cat > "$ws/demo/greet.c" <<'C'
#include <stdio.h>

void greet(const char *name) {
    printf("Hello, %s! Greetings from libgreet.\n", name);
}
C
    cat > "$ws/demo/main.c" <<'C'
void greet(const char *name);

int main(void) {
    greet("learner");
    return 0;
}
C
    chown learner:learner "$ws/demo/greet.c" "$ws/demo/main.c"
fi

# 2. The exercise: a program whose library lives in a private directory, with a random answer.
if [ -f "$record" ] && [ -x "$ws/oracle/bin/pm-oracle" ]; then
    exit 0
fi
install -d -m 700 /var/lib/linuxcourse
token=$(printf 'oracle-%04x%04x' $RANDOM $RANDOM)
printf '%s\n' "$token" > "$record"
chmod 600 "$record"
src=$(mktemp -d)
trap 'rm -rf "$src"' EXIT
rm -rf "$ws/oracle"
install -d -o learner -g learner "$ws/oracle" "$ws/oracle/bin" "$ws/oracle/lib"
cat > "$src/oracle.c" <<C
#include <stdio.h>
void prophesy(void) { printf("The oracle says: %s\n", "$token"); }
C
printf 'void prophesy(void);\nint main(void) { prophesy(); return 0; }\n' > "$src/main.c"
gcc -shared -fPIC -Wl,-soname,libpmoracle.so.1 -o "$ws/oracle/lib/libpmoracle.so.1" "$src/oracle.c"
ln -s libpmoracle.so.1 "$src/libpmoracle.so"
cp "$ws/oracle/lib/libpmoracle.so.1" "$src/"
gcc -o "$ws/oracle/bin/pm-oracle" "$src/main.c" -L"$src" -lpmoracle
chown -R learner:learner "$ws/oracle"
