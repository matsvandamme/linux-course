set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace acls
for u in alice bob; do
    getent passwd "$u" >/dev/null || useradd -m -s /bin/bash "$u"
done
# The playground lives outside ~ because /home/learner (mode 750) cannot be entered by others.
install -d -o learner -g learner -m 0755 /srv/acls
install -d -o learner -g learner -m 0755 /srv/acls/team
