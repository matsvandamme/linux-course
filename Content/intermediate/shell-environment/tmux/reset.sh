set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh

# End every tmux session the learner has: kill-server destroys all sessions, windows and panes.
runuser -u "$LEARNER" -- tmux kill-server >/dev/null 2>&1 || true
