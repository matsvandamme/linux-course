set -euo pipefail
cd /home/learner/lessons/links/app
newest=$(ls releases | sort | tail -n 1)
ln -s "releases/$newest" current
