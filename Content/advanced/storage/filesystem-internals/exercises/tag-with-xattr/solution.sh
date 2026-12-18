set -euo pipefail
f=/home/learner/lessons/filesystem-internals/budget.ods
setfattr -x user.status "$f"
setfattr -n user.approved-by -v finance "$f"
