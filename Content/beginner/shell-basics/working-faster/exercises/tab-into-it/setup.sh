set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace working-faster
ws=$LEARNER_HOME/lessons/working-faster
install -d -o learner -g learner \
    "$ws/this-directory-has-a-really-long-name-so-let-tab-complete-it" \
    "$ws/this-directory-is-a-decoy"
