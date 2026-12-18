set -euo pipefail
cat > /home/learner/.inputrc <<'RC'
# Keep the system-wide settings, then add my own.
$include /etc/inputrc
set completion-ignore-case on
RC
