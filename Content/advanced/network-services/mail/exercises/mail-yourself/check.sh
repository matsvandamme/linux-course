set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
box=/var/mail/learner
# Messages you've read and left with q in mail(1) move from the mailbox to ~/mbox.
boxes=()
for f in "$box" "$LEARNER_HOME/mbox"; do [ -f "$f" ] && boxes+=("$f"); done

running() { postfix status >/dev/null 2>&1; }
queued() { [ -n "$(find /var/spool/postfix/maildrop /var/spool/postfix/incoming /var/spool/postfix/active /var/spool/postfix/deferred -type f 2>/dev/null)" ]; }

[ ${#boxes[@]} -gt 0 ] && grep -x 'Subject: Postfix works' "${boxes[@]}" >/dev/null && \
    pass "Your message is in /var/mail/learner: mail handed it to Postfix, and Postfix's local agent appended it to your mailbox."
if ! running; then
    queued && fail "A message is waiting in Postfix's queue, but Postfix isn't running to deliver it. Start it with sudo postfix start."
    fail "Postfix isn't running. Start it with sudo postfix start, then send the message."
fi
queued && fail "Postfix is still working on a message. Wait a moment and check again; mailq shows the queue."
[ ${#boxes[@]} -gt 0 ] && fail "Mail arrives in /var/mail/learner, but none has the subject Postfix works, exactly. Use mail -s \"Postfix works\" learner."
fail "Postfix is running, but there's no mail for learner yet. Send one with mail -s \"Postfix works\" learner."
