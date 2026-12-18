set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/manipulating-files
record=/var/lib/linuxcourse/manipulating-files-sort-the-inbox

[ -f "$record" ] || fail "The inbox isn't set up. Use Reset Lesson to fill it."
[ -f "$ws/photos" ] && fail "photos is a file, not a folder: mv renamed a file to photos because the folder didn't exist. Move it back with mv photos inbox/<its name>, create the folder, and try again."
[ -f "$ws/notes" ] && fail "notes is a file, not a folder: mv renamed a file to notes because the folder didn't exist. Move it back to inbox under its old name, create the folder, and try again."
[ -d "$ws/photos" ] || fail "There's no photos folder in ~/lessons/manipulating-files yet."
[ -d "$ws/notes" ] || fail "There's no notes folder in ~/lessons/manipulating-files yet."

while read -r kind name; do
    if [ "$kind" = photo ]; then
        [ -e "$ws/photos/$name" ] && continue
        if [ -e "$ws/inbox/$name" ]; then
            case "$name" in
                *.JPG) fail "$name is still in the inbox. Globs are case-sensitive: *.jpg doesn't match .JPG." ;;
                *) fail "$name is still in the inbox. Every .jpg belongs in photos." ;;
            esac
        fi
        fail "$name isn't in photos, and it's not in the inbox either. Reset Lesson starts the exercise again."
    else
        [ -e "$ws/notes/$name" ] && continue
        [ -e "$ws/inbox/$name" ] && fail "$name is still in the inbox. Every .txt file belongs in notes."
        fail "$name isn't in notes, and it's not in the inbox either. Reset Lesson starts the exercise again."
    fi
done < "$record"
pass "Inbox sorted: every photo is in photos and every note is in notes."
