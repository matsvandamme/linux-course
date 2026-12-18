set -euo pipefail
cd /home/learner/lessons/regex-basics
grep '^[[:upper:]]\{2\}-[[:digit:]]\{4\}$' codes.txt > valid.txt
