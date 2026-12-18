set -euo pipefail
cd /home/learner/lessons/command-lists
{ echo "== who =="; whoami; echo "== where =="; hostname; } > report.txt
