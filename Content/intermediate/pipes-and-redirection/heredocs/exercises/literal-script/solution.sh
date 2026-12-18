set -euo pipefail
cd /home/learner/lessons/heredocs
cat > greet.sh <<'EOF'
#!/bin/bash
echo "Hello, $1! Today is $(date +%A)."
EOF
