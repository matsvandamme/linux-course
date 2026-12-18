set -euo pipefail
ws=/home/learner/lessons/resources
# The last number on the Mem: line is the available column.
awk '$1 == "Mem:" { print $NF }' "$ws/server-free.txt" > "$ws/available.txt"
