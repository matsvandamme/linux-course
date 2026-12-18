set -euo pipefail
cd /home/learner/lessons/command-lists
./build.sh && ./test.sh && ./ship.sh || echo "deploy failed" >> deploy.log
