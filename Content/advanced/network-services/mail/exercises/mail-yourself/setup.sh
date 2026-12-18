set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace mail

# Postfix creates its trigger FIFO (public/pickup) the first time it starts. Until then,
# every submission prints "postdrop: warning: unable to look up public/pickup". Start and
# stop it once so the lesson begins from a normal, initialised but stopped, mail system.
if [ ! -p /var/spool/postfix/public/pickup ] && ! postfix status >/dev/null 2>&1; then
    postfix start >/dev/null 2>&1
    postfix stop >/dev/null 2>&1
    for _ in $(seq 50); do
        pgrep -f '^/usr/lib/postfix/sbin/master' >/dev/null || pgrep -u postfix >/dev/null || break
        sleep 0.1
    done
fi
