set -euo pipefail
cd /home/learner/lessons/partitions
sfdisk -d old.img > old-table.txt
sfdisk -q new.img < old-table.txt
