set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
b=$LEARNER_HOME/lessons/manipulating-files/build

[ -d "$b" ] || fail "The build folder itself is gone. Use Reset Lesson to bring it back, and delete only what's inside."

for keep in main.c Makefile notes.tmp.txt tmp-plan.md page.tmpl; do
    [ -e "$b/$keep" ] || fail "$keep is gone, but its name doesn't end in .tmp. Preview a pattern with ls before rm; Reset Lesson brings the files back."
done

left=$(find "$b" -name '*.tmp' | wc -l)
if [ "$left" -gt 0 ]; then
    first=$(find "$b" -name '*.tmp' -printf '%P\n' | sort | head -n 1)
    fail "$left .tmp file(s) are still there, for example build/$first."
fi
[ -d "$b/cache" ] && fail "All the .tmp files are gone. Now remove the empty cache folder with rmdir."
[ -e "$b/cache" ] && fail "build/cache still exists, though it isn't a folder any more. Remove it."
pass "build is clean: only the .tmp files and the empty cache folder are gone."
