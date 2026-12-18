set -euo pipefail
cd /home/learner/lessons/heredocs
comm -23 <(sort required.txt) <(sort installed.txt) > missing.txt
