set -euo pipefail
cd /home/learner/lessons/structured-data
comm -23 <(sort -u expected.txt) <(sort -u logins.txt) > missing.txt
