set -euo pipefail
cd /home/learner/lessons/extended-regex
grep -oE '([0-9]{1,3}\.){3}[0-9]{1,3}' connections.log > ips.txt
