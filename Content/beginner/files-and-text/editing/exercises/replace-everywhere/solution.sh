set -euo pipefail
# The learner uses nano's Replace (Control-\, then A for All). The same edit with sed:
sed -i 's/staging/production/g' /home/learner/lessons/editing/deploy.conf
