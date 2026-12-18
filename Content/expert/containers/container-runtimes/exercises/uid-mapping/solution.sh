set -euo pipefail
ws=/home/learner/lessons/container-runtimes
k=$(sed -n 's/.*as uid \([0-9][0-9]*\)\..*/\1/p' "$ws/mapping.txt")
IFS=: read -r _ start count < <(grep '^learner:' /etc/subuid)
printf 'host=%s\nhighest=%s\n' "$(( start + k - 1 ))" "$count" > "$ws/mapping-answer.txt"
