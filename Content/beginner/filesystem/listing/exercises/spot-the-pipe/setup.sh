set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace listing

ws=$LEARNER_HOME/lessons/listing
dir=$ws/mystery
record=/var/lib/linuxcourse/listing-spot-the-pipe
install -d -o learner -g learner "$ws/answers"

# Keep an existing set (setup must be idempotent); build a fresh one otherwise.
if [ -f "$record" ] && [ -p "$dir/$(cat "$record")" ]; then
    exit 0
fi
rm -rf -- "$dir"
mkdir -p "$dir"

# Shuffle six names and give each a type: two files, two directories, one link, one pipe.
mapfile -t names < <(printf '%s\n' amber birch cedar delta ember fern | shuf)
printf 'Nothing special here.\n' > "$dir/${names[0]}"
printf 'Nor here.\n' > "$dir/${names[1]}"
mkdir "$dir/${names[2]}" "$dir/${names[3]}"
ln -s "${names[0]}" "$dir/${names[4]}"
mkfifo "$dir/${names[5]}"
chown -hR learner:learner "$dir"

install -d -m 700 /var/lib/linuxcourse
printf '%s\n' "${names[5]}" > "$record"
chmod 600 "$record"
