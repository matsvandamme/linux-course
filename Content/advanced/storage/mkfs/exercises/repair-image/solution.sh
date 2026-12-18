set -euo pipefail
img=/home/learner/lessons/mkfs/broken.img
# Exit status 1 means "errors corrected", which is what we want here.
rc=0
e2fsck -fy -b 8193 -B 1024 "$img" >/dev/null 2>&1 || rc=$?
[ "$rc" -le 2 ]
