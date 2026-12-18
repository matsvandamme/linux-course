set -euo pipefail
stat -L -c %i /proc/self/ns/net > /home/learner/lessons/namespaces-intro/net-ns.txt
