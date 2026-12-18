set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace working-faster
install -d -o learner -g learner "$LEARNER_HOME/lessons/working-faster/stamps"
