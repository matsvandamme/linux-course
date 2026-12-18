set -euo pipefail
curl -s -o /dev/null -w '%{http_code}\n' http://peer/secret > /home/learner/lessons/http/secret-status.txt
