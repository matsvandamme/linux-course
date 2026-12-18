set -euo pipefail
# Stop the workers this lesson started (they all run the compiled pf-worker from the lesson's bin folder)
# and forget which worker got which role.
pkill -KILL -u learner -f '/home/learner/lessons/method/bin/' 2>/dev/null || true
rm -f /var/lib/linuxcourse/pf-method-roles /var/lib/linuxcourse/pf-method-role-*
sleep 0.3
