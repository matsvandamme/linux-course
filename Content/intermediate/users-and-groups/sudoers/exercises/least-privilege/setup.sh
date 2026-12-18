set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace sudoers
if [ ! -f /var/lib/linuxcourse/sudoers.orig ]; then
    install -d -m 700 /var/lib/linuxcourse
    cp -p /etc/sudoers /var/lib/linuxcourse/sudoers.orig
fi
# alice is the exercise's user; dave is the account the lesson text works with.
for u in alice dave; do
    getent passwd "$u" >/dev/null || useradd -m -s /bin/bash "$u"
done
