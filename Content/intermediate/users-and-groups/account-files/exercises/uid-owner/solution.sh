set -euo pipefail
uid=$(grep -o '[0-9]\+' /home/learner/lessons/account-files/question.txt)
name=$(getent passwd "$uid" | cut -d: -f1)
[ -n "$name" ]
touch "/home/learner/lessons/account-files/uid-owner/$name"
