set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
dir=$LEARNER_HOME/lessons/make/broken

[ -f "$dir/Makefile" ] || fail "There's no Makefile in ~/lessons/make/broken. Use Reset Lesson to get the original back."
for f in main.c greet.c greet.h; do
    [ -f "$dir/$f" ] || fail "$f is missing from ~/lessons/make/broken. Use Reset Lesson."
done

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cp "$dir/main.c" "$dir/greet.c" "$dir/greet.h" "$dir/Makefile" "$tmp/"
chown -R learner:learner "$tmp"
chmod 755 "$tmp"
inlearner() { (cd "$tmp" && runuser -u learner -- "$@"); }

# Reference build, to know what the program should print.
ref=$(mktemp -d); chown learner:learner "$ref"
runuser -u learner -- gcc -o "$ref/ref" "$tmp/main.c" "$tmp/greet.c" || fail "The C sources don't compile. Only the Makefile should need changes."
want=$(runuser -u learner -- "$ref/ref"); rm -rf "$ref"

out=$(inlearner make 2>&1)
if [ $? -ne 0 ]; then
    first=$(printf '%s\n' "$out" | grep -E '\*\*\*|error' | head -n 1)
    fail "make still fails: ${first:-no message}"
fi
[ -x "$tmp/app" ] || fail "make ran, but its first target doesn't create ./app."
got=$(inlearner ./app 2>&1)
[ "$got" = "$want" ] || fail "app runs, but prints \"$got\" instead of \"$want\"."

# Header dependency: both objects include greet.h.
inlearner touch -d '2 hours ago' main.c greet.c greet.h Makefile app main.o greet.o
inlearner touch greet.h
inlearner make >/dev/null 2>&1
for o in main.o greet.o; do
    find "$tmp/$o" -newermt '1 hour ago' 2>/dev/null | grep -q . || fail "After touching greet.h, $o wasn't rebuilt, but it includes greet.h. A rule needs the header as a prerequisite."
done

# clean must work even when a file called "clean" exists.
inlearner touch clean
inlearner make clean >/dev/null 2>&1
if [ -e "$tmp/app" ] || ls "$tmp"/*.o >/dev/null 2>&1; then
    fail "make clean did nothing while a file named clean exists. Tell make that clean isn't a file."
fi
grep -Eq '^\.PHONY[[:space:]]*:.*\bclean\b' "$dir/Makefile" || fail "make clean works here, but the Makefile doesn't declare it with .PHONY."
pass "It builds, rebuilds when greet.h changes, and clean works even with a file called clean. Four mistakes, four classic lessons."
