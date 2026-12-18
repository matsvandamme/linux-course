set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/links
diary=$ws/diary.txt
journal=$ws/journal.txt

[ -f "$diary" ] || fail "diary.txt is missing from ~/lessons/links. Use Reset Lesson to bring it back."
[ -L "$journal" ] && fail "journal.txt is a symbolic link. This time make a hard link: remove it with rm, then use ln without -s."
[ -e "$journal" ] || fail "There's no journal.txt in ~/lessons/links yet."
[ -f "$journal" ] || fail "journal.txt exists but isn't a regular file."
if [ "$(stat -c %i "$diary")" = "$(stat -c %i "$journal")" ]; then
    pass "diary.txt and journal.txt are two names for inode $(stat -c %i "$journal"), whose link count is now $(stat -c %h "$journal")."
fi
fail "journal.txt is a separate file with its own inode, probably a copy. Remove it, then give diary.txt a second name with ln."
