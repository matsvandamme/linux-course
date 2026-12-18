set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace partitions
img=$LEARNER_HOME/lessons/partitions/disk.img
if [ ! -f "$img" ]; then
    truncate -s 256M "$img"
    chown learner:learner "$img"
fi
