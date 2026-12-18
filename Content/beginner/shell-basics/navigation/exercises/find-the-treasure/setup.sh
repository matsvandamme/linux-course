set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace navigation

maze=$LEARNER_HOME/lessons/navigation/maze
record=/var/lib/linuxcourse/navigation-treasure

# Keep an existing maze (setup must be idempotent); build a fresh one otherwise.
if [ -f "$record" ] && [ -f "$(cat "$record")/treasure.txt" ]; then
    exit 0
fi
rm -rf -- "$maze"

first=(north south east west)
second=(cave forest river tower)
third=(attic cellar garden library)
for a in "${first[@]}"; do
    for b in "${second[@]}"; do
        mkdir -p "$maze/$a/$b"
        # Two of the four rooms per area, so some paths are dead ends.
        for c in "${third[@]:$(( RANDOM % 3 )):2}"; do
            mkdir -p "$maze/$a/$b/$c"
        done
    done
done

rooms=()
while IFS= read -r dir; do rooms+=("$dir"); done < <(find "$maze" -mindepth 3 -type d | sort)
target=${rooms[$(( RANDOM % ${#rooms[@]} ))]}
echo "Well done, explorer." > "$target/treasure.txt"
chown -R learner:learner "$maze"

install -d -m 700 /var/lib/linuxcourse
printf '%s\n' "$target" > "$record"
chmod 600 "$record"
