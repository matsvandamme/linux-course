set -euo pipefail
sudo ss -Hulpn | awk '!d && /"socat"/ { for (i = 1; i <= NF; i++) if ($i ~ /:[0-9]+$/) { n = split($i, a, ":"); print a[n]; d = 1; break } }' \
    > /home/learner/lessons/sockets/udp-port
