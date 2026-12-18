set -euo pipefail
# Stop the processes this lesson's setups started (they run programs from the lesson's bin folder).
pkill -KILL -u learner -f '/home/learner/lessons/priorities-and-limits/bin/' 2>/dev/null || true
# Remove learner limits added in the limits-for-logins exercise (the image ships none).
rm -f /etc/security/limits.d/learner.conf
for f in /etc/security/limits.d/*.conf; do
    [ -f "$f" ] || continue
    if grep -Eq '^[[:space:]]*learner[[:space:]]' "$f"; then rm -f "$f"; fi
done
sed -i -E '/^[[:space:]]*learner[[:space:]]/d' /etc/security/limits.conf
sleep 0.2
