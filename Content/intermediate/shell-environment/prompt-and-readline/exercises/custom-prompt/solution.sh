set -euo pipefail
cat >> /home/learner/.bashrc <<'PROMPT'

# My prompt: the user name in bold green, the host, and only the last part of the directory.
PS1='\[\e[1;32m\]\u\[\e[0m\]@\h:\W\$ '
PROMPT
