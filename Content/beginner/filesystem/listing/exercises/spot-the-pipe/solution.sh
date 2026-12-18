set -euo pipefail
ws=/home/learner/lessons/listing
# The pipe is the line of ls -l whose type character is p.
name=$(ls -l "$ws/mystery" | awk '/^p/ { print $NF }')
[ -n "$name" ]
touch "$ws/answers/$name"
