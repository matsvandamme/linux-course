set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace listing

ws=$LEARNER_HOME/lessons/listing
dir=$ws/downloads
record=/var/lib/linuxcourse/listing-true-type
install -d -o learner -g learner "$ws/answers"

# Keep an existing set (setup must be idempotent); build a fresh one otherwise.
if [ -f "$record" ] && [ -f "$dir/$(cat "$record")" ]; then
    exit 0
fi
rm -rf -- "$dir"
mkdir -p "$dir"

names=(holiday.jpg invoice.pdf song.mp3 notes.txt slides.odp)
target=${names[$(( RANDOM % ${#names[@]} ))]}
for n in "${names[@]}"; do
    if [ "$n" = "$target" ]; then
        printf 'The real data was compressed.\nWell spotted.\n' | gzip -n > "$dir/$n"
    else
        printf 'This is plain text, whatever my name says.\n' > "$dir/$n"
    fi
done
chown -R learner:learner "$dir"

install -d -m 700 /var/lib/linuxcourse
printf '%s\n' "$target" > "$record"
chmod 600 "$record"
