set -euo pipefail
grep -E '^ns-helpdesk:' /etc/aliases >/dev/null || echo 'ns-helpdesk: learner' | sudo tee -a /etc/aliases >/dev/null
sudo newaliases
sudo postfix status >/dev/null 2>&1 || sudo postfix start 2>/dev/null
echo "The printer is on fire." | mail -s "Help needed" ns-helpdesk
for _ in $(seq 100); do
    grep -x 'X-Original-To: ns-helpdesk' /var/mail/learner >/dev/null 2>&1 && exit 0
    sleep 0.2
done
exit 1
