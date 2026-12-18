set -euo pipefail
ws=/home/learner/lessons/proc-and-sys
pid=$(cat "$ws/mystery.pid")
readlink "/proc/$pid/cwd" > "$ws/cwd.txt"
