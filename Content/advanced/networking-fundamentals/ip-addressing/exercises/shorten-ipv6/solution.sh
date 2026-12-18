set -euo pipefail
ws=/home/learner/lessons/ip-addressing
python3 -I -c 'import ipaddress, sys; print(ipaddress.ip_address(sys.argv[1]))' "$(cat "$ws/ipv6.txt")" > "$ws/short.txt"
