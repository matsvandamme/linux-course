set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace device-files
dir=$LEARNER_HOME/lessons/device-files/mystery

# Keep an existing set of mystery nodes (setup must be idempotent).
if [ -d "$dir" ] && [ -n "$(find "$dir" -mindepth 1 -maxdepth 1 2>/dev/null)" ]; then
    exit 0
fi
install -d -o learner -g learner "$dir"

# Six nodes with random names: the /dev/zero twin (c 1:5), a block device with the
# same numbers (b 1:5, a RAM disk), and four other character devices.
specs=("c 1 5" "b 1 5" "c 1 3" "c 1 7" "c 1 8" "c 5 0")
words=(amber birch cobalt dune ember fjord garnet harbour iris juniper kestrel lagoon)
mapfile -t picked < <(printf '%s\n' "${words[@]}" | shuf -n ${#specs[@]})
for i in "${!specs[@]}"; do
    read -r type major minor <<<"${specs[$i]}"
    mknod -m 644 "$dir/${picked[$i]}" "$type" "$major" "$minor"
done
