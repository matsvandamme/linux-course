set -euo pipefail
mkdir -p /home/learner/bin
cat > /home/learner/bin/whereami <<'SCRIPT'
#!/bin/bash
# whereami: who am I, and where am I?
whoami
pwd
SCRIPT
chmod +x /home/learner/bin/whereami
