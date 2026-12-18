set -euo pipefail
# Daemons the setups start.
pkill -KILL -x sshd 2>/dev/null || true
pkill -KILL -x rsyslogd 2>/dev/null || true
rm -rf /run/sshd /run/sshd.pid /run/rsyslogd.pid
# Practice accounts and the sudo rule.
for u in sec-dana sec-eli sec-finn sec-gus; do
    if getent passwd "$u" >/dev/null; then
        pkill -KILL -u "$u" 2>/dev/null || true
        userdel -r -f "$u" >/dev/null 2>&1 || true
    fi
    rm -rf -- "/home/$u" "/var/mail/$u"
    if getent group "$u" >/dev/null; then groupdel "$u" 2>/dev/null || true; fi
done
rm -f /etc/sudoers.d/sec-gus
# The backdoor the sudo-trail setup plants.
rm -f /var/tmp/.font-cache /var/tmp/.X11-lock /var/tmp/.pulse-cookie
# Logs: the files rsyslog creates don't exist in a fresh container; the login records start empty.
rm -f /var/log/auth.log /var/log/syslog /var/log/kern.log /var/log/mail.log /var/log/mail.err /var/log/ufw.log
for f in wtmp btmp lastlog faillog; do
    if [ -f "/var/log/$f" ]; then : > "/var/log/$f"; fi
done
rm -f /var/lib/linuxcourse/security-auditing-*
