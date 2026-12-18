set -euo pipefail
prog=/home/learner/lessons/strace/bin/pf-report
# Find the path it tried to open: a failed openat under /etc (the program itself exits with an error).
trace=$(strace -f -e trace=openat -e status=failed "$prog" 2>&1 || true)
path=$(printf '%s\n' "$trace" | awk 'match($0, /"\/etc\/pf-strace-cfg-[^"]*"/) { print substr($0, RSTART + 1, RLENGTH - 2); exit }')
[ -n "$path" ]
sudo mkdir -p "$(dirname "$path")"
printf 'mode=fast\n' | sudo tee "$path" >/dev/null
