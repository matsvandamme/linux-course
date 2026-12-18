set -euo pipefail
name=$(man -k snapshot | awk '/report a snapshot of the current processes/ && !found { print $1; found = 1 }')
[ -n "$name" ]
touch "/home/learner/lessons/getting-help/answer/$name"
