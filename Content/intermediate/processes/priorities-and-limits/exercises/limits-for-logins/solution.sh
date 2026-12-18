set -euo pipefail
printf '%s\n' 'learner  soft  nofile  4096' 'learner  hard  nofile  8192' | sudo tee /etc/security/limits.d/learner.conf >/dev/null
