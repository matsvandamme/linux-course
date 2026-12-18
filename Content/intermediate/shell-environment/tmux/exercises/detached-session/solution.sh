set -euo pipefail
# -d creates the session without attaching to it, which is the same state as after C-b d.
tmux new-session -d -s work
