set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/meet-the-shell
file=$ws/hello.txt

if [ -f "$file" ]; then
    owner=$(stat -c %U "$file")
    [ "$owner" = learner ] || fail "hello.txt exists but belongs to $owner. Create it as yourself, without sudo."
    pass "hello.txt is in your lesson folder."
fi
if [ -d "$file" ]; then
    fail "hello.txt is a directory. Remove it with rmdir $file and create a file with touch."
fi
other=$(find "$ws" -maxdepth 1 -iname 'hello.txt' -printf '%f\n' 2>/dev/null | head -n 1)
if [ -n "$other" ]; then
    fail "You created \"$other\". Linux file names are case-sensitive, so it has to be exactly hello.txt."
fi
if [ -f "$LEARNER_HOME/hello.txt" ]; then
    fail "hello.txt is in your home directory, not in ~/lessons/meet-the-shell. Include the folder in the path."
fi
fail "There's no hello.txt in ~/lessons/meet-the-shell yet."
