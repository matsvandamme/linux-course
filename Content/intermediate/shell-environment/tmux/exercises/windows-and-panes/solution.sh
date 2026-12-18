set -euo pipefail
tmux new-session -d -s lab -n editor
tmux new-window -t =lab: -n logs
tmux split-window -h -t =lab:logs
