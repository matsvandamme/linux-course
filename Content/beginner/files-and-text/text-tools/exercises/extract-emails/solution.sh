set -euo pipefail
cd /home/learner/lessons/text-tools
cut -d , -f 3 users.csv | tr 'A-Z' 'a-z' > emails.txt
