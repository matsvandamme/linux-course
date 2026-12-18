set -euo pipefail
ws=/home/learner/lessons/fork-and-exec
trace=$(mktemp)
strace -f -qq -e trace=process -o "$trace" "$ws/bin/pi-spawner" >/dev/null
# The first line is the spawner's own execve: its PID is the parent's.
parent=$(awk 'NR == 1 { print $1 }' "$trace")
children=$(awk -v p="$parent" '$1 == p && $2 ~ /^clone/' "$trace" | wc -l)
# Each child ends with exit_group(N) (possibly split by <unfinished ...>); N other than 0 is the failure.
status=$(awk -v p="$parent" '$1 != p && match($2, /^exit_group\([0-9]+/) {
    n = substr($2, 12, RLENGTH - 11); if (n != 0) print n }' "$trace" | sort -u | tr -d '\n')
rm -f "$trace"
printf 'children=%s\nstatus=%s\n' "$children" "$status" > "$ws/children.txt"
