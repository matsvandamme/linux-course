set -euo pipefail
ns=$(awk '/^The namespace/ {print $3}' /home/learner/lessons/routing-and-nat/dns-in-namespace.txt)
peer=$(getent hosts peer | awk '{print $1; exit}')
sudo mkdir -p "/etc/netns/$ns"
echo "nameserver $peer" | sudo tee "/etc/netns/$ns/resolv.conf" >/dev/null
