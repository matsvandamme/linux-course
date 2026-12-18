set -euo pipefail
f=/home/learner/lessons/first-script/greet.sh
cat > "$f" <<'SCRIPT'
#!/bin/bash
echo "Hello, scripting!"
SCRIPT
chmod +x "$f"
