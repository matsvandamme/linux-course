set -euo pipefail
# Stop the listeners of this lesson: the learner's nc servers and the UDP socat started by setup.
pkill -x nc || true
pkill -x socat || true
rm -f /var/lib/linuxcourse/networking-fundamentals/sockets-udp-port \
      /var/lib/linuxcourse/networking-fundamentals/sockets-tcp-port
