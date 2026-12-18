set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ans=$LEARNER_HOME/lessons/elf-and-linking/runpath/dynamic.txt
record=/var/lib/linuxcourse/bd-elf-and-linking-dynamic

[ -f "$record" ] || fail "This exercise's starting state is missing. Use Reset Lesson to set it up again."
[ -f "$ans" ] || fail "There's no dynamic.txt in ~/lessons/elf-and-linking/runpath yet."
rec() { awk -F= -v k="$1" '$1 == k { print substr($0, length(k) + 2) }' "$record"; }
val() { awk -F: -v k="$1" '{ key = tolower($1); gsub(/[ \t]/, "", key) } key == k { v = substr($0, index($0, ":") + 1); gsub(/^[ \t]+|[ \t\r]+$/, "", v); sub(/\/$/, "", v); print v; exit }' "$ans"; }

for k in needed runpath prints; do
    [ -n "$(val $k)" ] || fail "dynamic.txt has no \"$k:\" line."
done
[ "$(val needed)" = "$(rec needed)" ] || fail "The \"needed:\" line is wrong. chime has two NEEDED entries; one is the C library, and you want the other one's soname, exactly as readelf prints it."
[ "$(val runpath)" = "$(rec runpath)" ] || fail "The \"runpath:\" line doesn't match the RUNPATH entry in chime's dynamic section. Read it with readelf -d, and copy the directory."
[ "$(val prints)" = "$(rec prints)" ] || fail "The \"prints:\" line is wrong. Run chime, and copy the tone name it plays."
pass "chime needs $(rec needed), and finds it through a RUNPATH baked into the file, so it runs without LD_LIBRARY_PATH."
