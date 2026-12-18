set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/listing
record=/var/lib/linuxcourse/listing-spot-the-pipe

[ -f "$record" ] || fail "The mystery folder isn't set up. Use Reset Lesson to build it."
pipe=$(cat "$record")

[ -e "$ws/answers/$pipe" ] && pass "$pipe is the named pipe: its line in ls -l starts with p."
for name in amber birch cedar delta ember fern; do
    if [ -e "$ws/answers/$name" ]; then
        kind=$(stat -c %F "$ws/mystery/$name" 2>/dev/null || echo "missing entry")
        fail "$name is a $kind, not a named pipe. Remove answers/$name and look at the first character of each line of ls -l."
    fi
done
fail "There's no answer in ~/lessons/listing/answers yet."
