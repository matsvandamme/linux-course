set -euo pipefail
ws=/home/learner/lessons/rootfs
for f in /usr/bin/jq $(ldd /usr/bin/jq | grep -o '/[^ ]*'); do
    sudo cp --parents "$f" "$ws/dyn-rootfs"
done
