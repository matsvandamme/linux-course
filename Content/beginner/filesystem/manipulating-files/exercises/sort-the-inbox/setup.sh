set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace manipulating-files

ws=$LEARNER_HOME/lessons/manipulating-files
record=/var/lib/linuxcourse/manipulating-files-sort-the-inbox

# Keep an existing inbox (setup must be idempotent); build a fresh one otherwise.
if [ -f "$record" ] && { [ -d "$ws/inbox" ] || [ -e "$ws/photos" ] || [ -e "$ws/notes" ]; }; then
    exit 0
fi
rm -rf -- "$ws/inbox"
mkdir -p "$ws/inbox"

install -d -m 700 /var/lib/linuxcourse
: > "$record.new"
add() {  # add <kind> <name>
    touch "$ws/inbox/$2"
    printf '%s %s\n' "$1" "$2" >> "$record.new"
}
# Distinct four-digit numbers for the file names, handed out one by one.
mapfile -t nums < <(shuf -i 1000-9999 -n 20)
next=0
num() { n=${nums[$next]}; next=$(( next + 1 )); }
for _ in $(seq $(( RANDOM % 3 + 3 ))); do num; add photo "IMG_$n.jpg"; done
num; add photo "beach-$n.jpg"
for _ in $(seq $(( RANDOM % 2 + 1 ))); do num; add photo "DSC_$n.JPG"; done
for word in meeting-notes shopping-list ideas todo; do
    [ $(( RANDOM % 4 )) -eq 0 ] && continue
    num; add note "$word-$n.txt"
done
num; add note "journal-$n.txt"
chown -R learner:learner "$ws/inbox"
mv "$record.new" "$record"
chmod 600 "$record"
