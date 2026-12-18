set -euo pipefail
plan=/home/learner/lessons/bridges/three-on-a-bridge.txt
sudo ip link add an-b3br type bridge
sudo ip link set an-b3br up
n=0
for line in first second third; do
    n=$(( n + 1 ))
    ns=$(awk -v w="$line" '$1 == w {print $3}' "$plan")
    addr=$(awk -v w="$line" '$1 == w {print $5}' "$plan")
    sudo ip link add "an-b3p$n" type veth peer name "an-b3q$n"
    sudo ip link set "an-b3q$n" netns "$ns"
    sudo ip link set "an-b3p$n" master an-b3br up
    sudo ip -n "$ns" addr add "$addr" dev "an-b3q$n"
    sudo ip -n "$ns" link set "an-b3q$n" up
done
