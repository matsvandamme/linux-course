set -euo pipefail
plan=/home/learner/lessons/network-namespaces/connect-two.txt
ns1=$(awk '/^first/ {print $3}' "$plan")
ip1=$(awk '/^first/ {print $5}' "$plan")
ns2=$(awk '/^second/ {print $3}' "$plan")
ip2=$(awk '/^second/ {print $5}' "$plan")
sudo ip link add an-ca type veth peer name an-cb
sudo ip link set an-ca netns "$ns1"
sudo ip link set an-cb netns "$ns2"
sudo ip -n "$ns1" addr add "$ip1" dev an-ca
sudo ip -n "$ns2" addr add "$ip2" dev an-cb
sudo ip -n "$ns1" link set an-ca up
sudo ip -n "$ns2" link set an-cb up
