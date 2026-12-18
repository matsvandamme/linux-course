set -euo pipefail
name=$(sudo getent shadow erin frank gina | awk -F: '$2 ~ /^!/ { print $1 }')
[ -n "$name" ]
touch "/home/learner/lessons/account-files/locked/$name"
