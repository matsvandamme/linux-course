set -euo pipefail
gid=$(getent passwd dana | cut -d: -f4)
group=$(getent group "$gid" | cut -d: -f1)
[ -n "$group" ]
touch "/home/learner/lessons/account-files/primary-group/$group"
