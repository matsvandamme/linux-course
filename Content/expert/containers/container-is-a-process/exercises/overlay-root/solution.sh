set -euo pipefail
opts=$(findmnt -no OPTIONS /)
upper=$(tr ',' '\n' <<< "$opts" | sed -n 's/^upperdir=//p')
layers=$(tr ',' '\n' <<< "$opts" | sed -n 's/^lowerdir=//p' | tr ':' '\n' | wc -l)
printf 'upperdir=%s\nlayers=%s\n' "$upper" "$layers" > /home/learner/lessons/container-is-a-process/overlay.txt
