set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace elf-and-linking
ws=$LEARNER_HOME/lessons/elf-and-linking
record=/var/lib/linuxcourse/bd-elf-and-linking-dynamic
if [ -f "$record" ] && [ -x "$ws/runpath/chime" ]; then
    exit 0
fi
tag=$(printf '%04x' $((RANDOM % 65536)))
token=$(printf 'tone-%04x%04x' $RANDOM $RANDOM)
soname=libtone$tag.so.2
libdir=$ws/runpath/lib-$tag
install -d -m 700 /var/lib/linuxcourse
printf 'needed=%s\nrunpath=%s\nprints=%s\n' "$soname" "$libdir" "$token" > "$record"
chmod 600 "$record"
rm -rf "$ws/runpath"
install -d -o learner -g learner "$ws/runpath" "$libdir"
src=$(mktemp -d)
trap 'rm -rf "$src"' EXIT
printf 'const char *tone_name(void) { return "%s"; }\n' "$token" > "$src/tone.c"
cat > "$src/main.c" <<'C'
#include <stdio.h>

const char *tone_name(void);

int main(void) {
    printf("chime plays %s\n", tone_name());
    return 0;
}
C
gcc -shared -fPIC -Wl,-soname,"$soname" -o "$libdir/$soname" "$src/tone.c"
ln -s "$soname" "$libdir/libtone$tag.so"
gcc -o "$ws/runpath/chime" "$src/main.c" -L"$libdir" -ltone"$tag" -Wl,-rpath,"$libdir"
rm -f "$libdir/libtone$tag.so"
chown -R learner:learner "$ws/runpath"
