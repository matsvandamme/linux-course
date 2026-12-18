set -euo pipefail
cd /home/learner/lessons/regex-basics
grep '\<\([[:alpha:]][[:alpha:]]*\) \1\>' draft.txt > doubles.txt
