set -euo pipefail
sudo DEBIAN_FRONTEND=noninteractive apt-get install -y -q cowsay >/dev/null 2>&1
# cowsay lives in /usr/games, which isn't on this terminal's PATH.
/usr/games/cowsay "Hello from apt" > /home/learner/lessons/apt-basics/moo.txt
