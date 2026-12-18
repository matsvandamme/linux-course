set -euo pipefail
port=$(cat /home/learner/lessons/sockets/tcp-port)
setsid nc -lk "$port" < /dev/null > /dev/null 2>&1 &
sleep 0.5
