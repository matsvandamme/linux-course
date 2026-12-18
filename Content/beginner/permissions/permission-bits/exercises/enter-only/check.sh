set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/permission-bits
record=/var/lib/linuxcourse/permission-bits-vault

[ -f "$record" ] && [ -f "$ws/vault/note.txt" ] || fail "The vault folder is missing. Use Reset Lesson to put it back."
word=$(cat "$record")
[ -e "$ws/word-$word" ] && pass "In you went. x on vault let you reach note.txt by name, even though ls can't show you what else is in there."
other=$(find "$ws" -maxdepth 1 -name 'word-*' -printf '%f\n' 2>/dev/null | head -n 1)
[ -n "$other" ] && fail "\"$other\" doesn't match the password in note.txt. Remove it and copy the word exactly."
fail "There's no word-… file in ~/lessons/permission-bits yet. You can't list vault, but you know the name of the file inside."
