set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh

getent passwd bob >/dev/null || fail "The account bob is missing. Use Reset Lesson to bring him back."
works=no
sudo -l -U bob /usr/bin/apt-get update >/dev/null 2>&1 && works=yes

if [ $works = yes ] && [ -e /etc/sudoers.d/bob ]; then
    visudo -cq >/dev/null 2>&1 || fail "bob's rule works, but sudo -l is happy while visudo -c is not. Run sudo visudo -c and fix what it reports."
    [ -e /etc/sudoers.d/bob.conf ] && fail "bob's rule works, but /etc/sudoers.d/bob.conf is still there. Remove the leftover copy."
    pass "bob may run apt-get update now. The file was fine all along; only its name hid it from sudo."
fi
if [ $works = yes ]; then
    fail "bob's rule works, but not from /etc/sudoers.d/bob. Keep the rule in that drop-in, without a dot in the name."
fi
if [ -e /etc/sudoers.d/bob.conf ]; then
    fail "sudo -l -U bob still finds no rule. Read the README in /etc/sudoers.d about which file names are skipped."
fi
if [ -e /etc/sudoers.d/bob ]; then
    fail "/etc/sudoers.d/bob exists, but bob still can't run /usr/bin/apt-get update. Check it with sudo visudo -c."
fi
fail "bob.conf is gone, but there's no /etc/sudoers.d/bob either. Use Reset Lesson to get the file back."
