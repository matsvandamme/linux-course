set -euo pipefail
# Remove the learner's networkd file .
rm -f /etc/systemd/network/50-nf-lab.network
rm -f /var/lib/linuxcourse/networking-fundamentals/network-configuration-request
