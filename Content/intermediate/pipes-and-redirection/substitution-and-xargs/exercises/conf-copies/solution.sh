set -euo pipefail
cd /home/learner/lessons/substitution-and-xargs/conf
ls *.conf | xargs -I {} cp {} {}.bak
