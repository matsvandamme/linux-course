set -euo pipefail
plan=/home/learner/lessons/routing-and-nat/route-between.txt
left=$(awk '/^left/ {print $3}' "$plan")
router=$(awk '/^router/ {print $3}' "$plan")
right=$(awk '/^right/ {print $3}' "$plan")
gw_a=$(awk '/^router/ {print $5}' "$plan"); gw_a=${gw_a%/24}
gw_b=$(awk '/^router/ {print $7}' "$plan"); gw_b=${gw_b%/24}
sudo ip netns exec "$router" sh -c 'mount -o remount,rw /proc/sys && sysctl -w net.ipv4.ip_forward=1'
sudo ip -n "$left" route add default via "$gw_a"
sudo ip -n "$right" route add default via "$gw_b"
