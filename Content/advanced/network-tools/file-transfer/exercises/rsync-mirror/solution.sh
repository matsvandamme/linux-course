set -euo pipefail
cd /home/learner/lessons/file-transfer
rsync -a site/ peer:public/
