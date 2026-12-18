set -euo pipefail
ws=/home/learner/lessons/chown-and-sudo
code=$(sudo cat "$ws/secret.txt" | awk '{ print $NF }')
touch "$ws/code-$code"
