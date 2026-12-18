set -euo pipefail
cat > /home/learner/lessons/first-script/project-env.sh <<'SCRIPT'
# project-env.sh: source me, don't run me.
export PROJECT_DIR="$HOME/lessons/first-script/project"
cd "$PROJECT_DIR"
SCRIPT
