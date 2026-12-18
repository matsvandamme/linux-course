set -euo pipefail
sudo postfix status >/dev/null 2>&1 || sudo postfix start 2>/dev/null
echo "Hello from the Local mail lesson." | mail -s "Postfix works" learner
for _ in $(seq 100); do
    grep -x 'Subject: Postfix works' /var/mail/learner >/dev/null 2>&1 && exit 0
    sleep 0.2
done
exit 1
