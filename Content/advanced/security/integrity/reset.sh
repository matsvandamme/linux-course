set -euo pipefail
# gpg starts a gpg-agent per home directory; stop the ones that used this lesson's folders.
pkill -KILL -u learner -f 'gpg-agent --homedir /home/learner/lessons/integrity' 2>/dev/null || true
pkill -KILL -u learner -f 'keyboxd --homedir /home/learner/lessons/integrity' 2>/dev/null || true
rm -f /var/lib/linuxcourse/security-integrity-*
