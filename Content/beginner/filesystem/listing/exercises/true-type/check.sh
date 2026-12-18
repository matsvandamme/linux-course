set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/listing
record=/var/lib/linuxcourse/listing-true-type

[ -f "$record" ] || fail "The downloads folder isn't set up. Use Reset Lesson to build it."
target=$(cat "$record")

[ -e "$ws/answers/$target" ] && pass "$target is really gzip-compressed data. file reads the first bytes, the magic number, and ignores the name."
for name in holiday.jpg invoice.pdf song.mp3 notes.txt slides.odp; do
    if [ -e "$ws/answers/$name" ]; then
        fail "$name is plain text inside, despite its name. Remove answers/$name and run file on every file in downloads."
    fi
done
fail "There's no answer for the downloads folder in ~/lessons/listing/answers yet."
