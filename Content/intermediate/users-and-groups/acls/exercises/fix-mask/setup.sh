set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace acls
for u in alice bob; do
    getent passwd "$u" >/dev/null || useradd -m -s /bin/bash "$u"
done
# The playground lives outside ~ because /home/learner (mode 750) cannot be entered by others.
install -d -o learner -g learner -m 0755 /srv/acls
f=/srv/acls/budget.csv
if [ ! -e "$f" ]; then
    printf 'item,amount\nservers,1200\n' > "$f"
    chown learner:learner "$f"
    chmod 0640 "$f"
    setfacl -m u:alice:rw "$f"
    # A later chmod lowered the mask, so alice's rw entry only works as r.
    chmod g-w "$f"
fi
