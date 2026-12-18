set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace filesystem-internals
img=$LEARNER_HOME/lessons/filesystem-internals/office.img

# Keep an existing image (setup must be idempotent).
[ -f "$img" ] && exit 0
tmp=$(mktemp -d)
mkdir -p "$tmp/archive" "$tmp/projects"
# A random number of older files, so plan.txt's inode number varies.
for i in $(seq 1 $(( 3 + RANDOM % 20 ))); do
    printf 'memo %d\n' "$i" > "$tmp/archive/memo-$i.txt"
done
printf 'Step 1: understand inodes\n' > "$tmp/projects/plan.txt"
printf 'Budget: modest\n' > "$tmp/projects/budget.txt"
mkfs.ext4 -q -L office -d "$tmp" "$img" 16M >/dev/null
rm -rf -- "$tmp"
chown learner:learner "$img"
