set -euo pipefail
ws=/home/learner/lessons/capabilities/stuck
sudo setcap -r "$ws/reader"
sudo setcap cap_dac_override=ep "$ws/reader"
