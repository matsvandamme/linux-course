set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
f=/etc/sudoers.d/backup

getent passwd carol >/dev/null || fail "The account carol is missing. Use Reset Lesson to bring her back."
[ -e "$f" ] || fail "There's no /etc/sudoers.d/backup yet. Fix the draft, check it with visudo -cf, then install it."
visudo -cqf "$f" >/dev/null 2>&1 || fail "/etc/sudoers.d/backup still has a syntax error, and sudo ignores the broken entry. Validate the draft with visudo -cf before installing it."
perms=$(stat -c '%a %U:%G' "$f")
[ "$perms" = "440 root:root" ] || fail "The rule is valid, but the file is $perms. It should be 440 root:root: sudo chmod 0440 $f."
sudo -l -U carol /usr/bin/rsync >/dev/null 2>&1 || fail "The file is valid, but carol still can't run /usr/bin/rsync. Compare it with the draft."
sudo -l -U carol 2>/dev/null | grep -F 'NOPASSWD: /usr/bin/rsync' >/dev/null \
    || fail "carol can run rsync, but she'd be asked for a password. The rule must keep its NOPASSWD tag, followed by a colon."
pass "The rule is valid, installed with mode 440, and carol can run rsync as root without a password."
