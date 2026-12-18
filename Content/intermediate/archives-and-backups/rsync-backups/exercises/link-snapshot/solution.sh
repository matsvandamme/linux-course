set -euo pipefail
cd /home/learner/lessons/rsync-backups
rsync -a --link-dest=../day1 data/ snapshots/day2/
