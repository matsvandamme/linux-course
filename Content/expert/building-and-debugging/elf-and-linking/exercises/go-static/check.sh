set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
dir=$LEARNER_HOME/lessons/elf-and-linking/static

[ -f "$dir/greeter.c" ] || fail "greeter.c is missing from ~/lessons/elf-and-linking/static. Use Reset Lesson."
for f in greeter greeter-static; do
    [ -x "$dir/$f" ] || fail "There's no executable $f in ~/lessons/elf-and-linking/static yet."
done
want=$(awk -F'"' '/printf/ { sub(/\\n$/, "", $2); print $2 }' "$dir/greeter.c")
for f in greeter greeter-static; do
    got=$(runuser -u learner -- "$dir/$f" 2>&1)
    [ "$got" = "$want" ] || fail "$f runs, but prints \"$got\" instead of \"$want\". Was it built from greeter.c?"
done
needed() { readelf -d "$1" 2>/dev/null | grep -c 'NEEDED'; }
[ "$(needed "$dir/greeter")" -ge 1 ] || fail "greeter should be the normal, dynamically linked build, with libc.so.6 among its NEEDED entries."
file -b "$dir/greeter-static" | grep -q 'statically linked' || fail "greeter-static is still dynamically linked. gcc has a link option that puts the libraries into the file."
[ "$(needed "$dir/greeter-static")" -eq 0 ] || fail "greeter-static still lists shared libraries (NEEDED), so it isn't self-contained."
[ "$(stat -c %s "$dir/greeter-static")" -gt "$(stat -c %s "$dir/greeter")" ] || fail "greeter-static should be larger than greeter, because it carries its own copy of the C library code it uses."
pass "Same source, two programs: greeter asks ld.so for libc.so.6 at every start; greeter-static carries what it needs, and is much bigger."
