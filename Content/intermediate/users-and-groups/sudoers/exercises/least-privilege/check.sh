set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
f=/etc/sudoers.d/webadmin

getent passwd alice >/dev/null || fail "The account alice is missing. Use Reset Lesson to bring her back."
if [ ! -e "$f" ]; then
    dotted=$(find /etc/sudoers.d -maxdepth 1 -name 'webadmin.*' -printf '%f\n' | head -n 1)
    [ -n "$dotted" ] && fail "You created $dotted, but sudo ignores drop-in files whose names contain a dot. Call it webadmin."
    fail "There's no /etc/sudoers.d/webadmin yet."
fi
visudo -cqf "$f" >/dev/null 2>&1 || fail "/etc/sudoers.d/webadmin has a syntax error. Run sudo visudo -cf /etc/sudoers.d/webadmin to see where."
perms=$(stat -c '%a %U:%G' "$f")
[ "$perms" = "440 root:root" ] || fail "The rule parses, but the file is $perms. Drop-ins should be 440 root:root, or visudo -c reports bad permissions: sudo chmod 0440 $f."

allowed() { sudo -l -U alice "$@" >/dev/null 2>&1; }
allowed /usr/sbin/nginx -t || fail "alice can't run /usr/sbin/nginx -t as root yet. Check sudo -l -U alice, and use the full path."
allowed /usr/sbin/nginx -s reload || fail "alice can run nginx -t, but not /usr/sbin/nginx -s reload yet."
allowed /usr/sbin/nginx -s stop && fail "alice can also run nginx -s stop, so the rule is too broad. A command without arguments in sudoers allows any arguments; list the two exact command lines."
allowed /usr/bin/bash && fail "alice can run a root shell with this rule. Give her only the two nginx commands."
allowed /usr/bin/id && fail "alice can run other commands too. Give her only the two nginx commands."
pass "alice can run exactly nginx -t and nginx -s reload as root, and nothing else."
