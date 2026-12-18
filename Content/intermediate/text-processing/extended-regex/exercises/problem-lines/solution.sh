set -euo pipefail
cd /home/learner/lessons/extended-regex
grep -E '^[^ ]+ (WARN|ERROR) ' app.log > problems.txt
