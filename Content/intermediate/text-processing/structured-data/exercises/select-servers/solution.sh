set -euo pipefail
cd /home/learner/lessons/structured-data
jq -r '.[] | select(.role == "web" and .env == "prod") | .name' inventory.json > prod-web.txt
