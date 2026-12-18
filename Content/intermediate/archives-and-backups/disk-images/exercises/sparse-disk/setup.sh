set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace disk-images
install -d -o learner -g learner "$LEARNER_HOME/lessons/disk-images/demo"
