set -euo pipefail
# The whereami exercise creates ~/bin/whereami outside the workspace: remove it, and ~/bin
# itself if nothing else is in it.
rm -f /home/learner/bin/whereami
rmdir /home/learner/bin 2>/dev/null || true
