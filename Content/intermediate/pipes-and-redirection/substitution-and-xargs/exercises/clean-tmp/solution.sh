set -euo pipefail
cd /home/learner/lessons/substitution-and-xargs
find cache -name '*.tmp' -print0 | xargs -0 rm
