set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace hierarchy
install -d -o learner -g learner "$LEARNER_HOME/lessons/hierarchy/myroot"
