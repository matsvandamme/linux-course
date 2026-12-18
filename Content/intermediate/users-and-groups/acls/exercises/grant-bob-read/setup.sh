set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace acls
for u in alice bob; do
    getent passwd "$u" >/dev/null || useradd -m -s /bin/bash "$u"
done
# The playground lives outside ~ because /home/learner (mode 750) cannot be entered by others.
install -d -o learner -g learner -m 0755 /srv/acls
f=/srv/acls/report.txt
if [ ! -e "$f" ]; then
    printf 'Q3 report: draft. Not for general distribution.\n' > "$f"
    chown learner:learner "$f"
    chmod 0640 "$f"
fi
