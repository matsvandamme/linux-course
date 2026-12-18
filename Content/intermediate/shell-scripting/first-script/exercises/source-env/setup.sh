set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace first-script
install -d -o learner -g learner "$LEARNER_HOME/lessons/first-script/project"
