set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
box=/var/mail/learner
# Messages you've read and left with q in mail(1) move from the mailbox to ~/mbox.
boxes=()
for f in "$box" "$LEARNER_HOME/mbox"; do [ -f "$f" ] && boxes+=("$f"); done

grep -E '^ns-helpdesk[[:space:]]*:' /etc/aliases >/dev/null || \
    fail "/etc/aliases has no ns-helpdesk entry yet. Add a line ns-helpdesk: followed by your user name."
target=$(postalias -q ns-helpdesk hash:/etc/aliases 2>/dev/null)
[ -n "$target" ] || fail "ns-helpdesk is in /etc/aliases, but not in the database Postfix reads, /etc/aliases.db. Run sudo newaliases."
grep -E '(^|[ ,])learner($|[ ,])' <<<"$target" >/dev/null || \
    fail "ns-helpdesk currently expands to \"$target\". It should deliver to learner."
[ ${#boxes[@]} -gt 0 ] && grep -E '^X-Original-To: ns-helpdesk(@.*)?$' "${boxes[@]}" >/dev/null && \
    pass "Mail for ns-helpdesk lands in your mailbox. The X-Original-To header still shows the address it was sent to."
postfix status >/dev/null 2>&1 || fail "The alias is ready, but Postfix isn't running. Start it with sudo postfix start, then send the message."
[ ${#boxes[@]} -gt 0 ] && grep -F 'unknown user: "ns-helpdesk"' "${boxes[@]}" >/dev/null && \
    fail "An earlier message to ns-helpdesk bounced (unknown user) because the alias didn't exist yet. Send a new one now."
fail "The alias is ready. Now send a message to ns-helpdesk with mail."
