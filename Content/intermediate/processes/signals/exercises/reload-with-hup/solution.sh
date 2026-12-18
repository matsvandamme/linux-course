set -euo pipefail
sed -i 's/^greeting=.*/greeting=Good evening/' /home/learner/lessons/signals/greeter.conf
pkill -HUP -u learner -x greeter
sleep 0.5
