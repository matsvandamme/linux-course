set -euo pipefail
# Undo everything this lesson changed outside the workspace: stop Postfix, empty its
# queues, remove the ns-helpdesk alias (and rebuild the alias database), and delete the
# learner's mailbox (and ~/mbox, where mail(1) moves messages that have been read).
postfix stop >/dev/null 2>&1 || true
pkill -TERM -f '^/usr/lib/postfix/sbin/master' || true
for _ in $(seq 50); do
    pgrep -f '^/usr/lib/postfix/sbin/master' >/dev/null || pgrep -u postfix >/dev/null || break
    sleep 0.1
done
pkill -KILL -u postfix || true

postsuper -d ALL >/dev/null 2>&1 || true
find /var/spool/postfix/maildrop -type f -delete

sed -i '/^ns-helpdesk[[:space:]]*:/d' /etc/aliases
newaliases

rm -f /var/mail/learner /home/learner/mbox
