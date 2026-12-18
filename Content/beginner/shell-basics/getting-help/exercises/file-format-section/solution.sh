set -euo pipefail
# Read the section list from the real manual (no early-exiting grep, so pipefail stays quiet).
man man | grep 'File formats and conventions' >/dev/null
touch /home/learner/lessons/getting-help/section-5
