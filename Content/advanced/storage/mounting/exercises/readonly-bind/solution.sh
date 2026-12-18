set -euo pipefail
ws=/home/learner/lessons/mounting
sudo mount --bind "$ws/library" "$ws/readonly"
sudo mount -o remount,bind,ro "$ws/readonly"
