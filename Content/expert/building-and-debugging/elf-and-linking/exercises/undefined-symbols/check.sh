set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
dir=$LEARNER_HOME/lessons/elf-and-linking/needs
obj=$dir/plugin.o
ans=$dir/undefined.txt

[ -f "$obj" ] || fail "~/lessons/elf-and-linking/needs/plugin.o is missing. Use Reset Lesson to create it again."
[ -f "$ans" ] || fail "There's no undefined.txt in ~/lessons/elf-and-linking/needs yet."
want=$(nm -u "$obj" | awk '{ print $NF }' | LC_ALL=C sort -u)
# Accept "name", "U name" and trailing spaces; ignore blank lines.
got=$(awk 'NF { print $NF }' "$ans" | LC_ALL=C sort -u)
[ -n "$got" ] || fail "undefined.txt is empty."
if [ "$got" = "$want" ]; then
    pass "Exactly the symbols the linker will have to find elsewhere: $(printf '%s\n' "$want" | wc -l) of them. The hook functions are the ones no library will ever provide."
fi
missing=$(comm -13 <(printf '%s\n' "$got") <(printf '%s\n' "$want") | wc -l)
extra=$(comm -23 <(printf '%s\n' "$got") <(printf '%s\n' "$want") | wc -l)
if [ "$extra" -gt 0 ]; then
    fail "undefined.txt lists $extra name(s) that plugin.o defines itself or doesn't use. Only the symbols marked U count."
fi
fail "undefined.txt is missing $missing undefined symbol(s). List every one that nm marks U."
