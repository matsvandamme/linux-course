set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace mkfs
img=$LEARNER_HOME/lessons/mkfs/archive.img
if [ ! -f "$img" ]; then
    truncate -s 64M "$img"
    chown learner:learner "$img"
fi
