set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh

visudo -cq >/dev/null 2>&1 || fail "visudo -c reports a syntax error, so sudo may refuse to work. Fix the file with sudo visudo -f /etc/sudoers.d/sec-team."
getent passwd sec-intern >/dev/null || fail "sec-intern no longer exists. Remove the sudo rule, not the account."
getent passwd sec-web >/dev/null || fail "sec-web no longer exists. Use Reset Lesson to bring it back."
intern=$(sudo -l -U sec-intern 2>&1)
case $intern in
    *"is not allowed to run sudo"*) ;;
    *) fail "sudo -l -U sec-intern still lists commands sec-intern may run as root." ;;
esac
web=$(sudo -l -U sec-web 2>&1)
case $web in
    *"/usr/sbin/nginx -t"*) ;;
    *) fail "sec-web lost its rule. It still needs to run /usr/sbin/nginx -t; only sec-intern's rule had to go." ;;
esac
pass "sec-intern has no sudo rights left, and sec-web keeps its single, narrow rule."
