set -euo pipefail
req=/home/learner/lessons/network-configuration/request.txt
field() { awk -F': *' -v k="$1" '$1 == k { print $2 }' "$req"; }
printf '[Match]\nName=%s\n\n[Network]\nAddress=%s\nGateway=%s\nDNS=%s\n' \
    "$(field Interface)" "$(field Address)" "$(field Gateway)" "$(field 'DNS server')" \
    | sudo tee /etc/systemd/network/50-nf-lab.network > /dev/null
