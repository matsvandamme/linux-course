set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
file=/etc/security/limits.d/learner.conf

# Start a new login session for learner, which runs PAM and so pam_limits, and ask for its limits.
soft=$(runuser -l "$LEARNER" -c 'ulimit -Sn' 2>/dev/null)
hard=$(runuser -l "$LEARNER" -c 'ulimit -Hn' 2>/dev/null)

if [ "$soft" = 4096 ] && [ "$hard" = 8192 ]; then
    pass "A new login for learner now starts with 4096 open files (soft) and 8192 (hard). Your current terminal keeps its old limits: pam_limits only acts at login."
fi
[ -e "$file" ] || fail "There's no $file yet, and a new login still gets soft $soft, hard $hard."
fail "With your settings, a new login for learner gets a soft limit of $soft and a hard limit of $hard open files. Check each line: domain, type, item, value."
