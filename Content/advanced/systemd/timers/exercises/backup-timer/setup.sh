set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace timers
ws=$LEARNER_HOME/lessons/timers
install -d -o learner -g learner "$ws/notes" "$ws/backups"
[ -f "$ws/notes/todo.txt" ] || install -o learner -g learner -m 644 /dev/null "$ws/notes/todo.txt"
echo "Learn systemd timers" > "$ws/notes/todo.txt"
cat > "$ws/backup.sh" <<'SCRIPT'
#!/bin/bash
# Archives ~/lessons/timers/notes into ~/lessons/timers/backups.
set -euo pipefail
cd /home/learner/lessons/timers
tar -czf "backups/notes-$(date +%Y%m%d-%H%M%S).tar.gz" notes
SCRIPT
chown learner:learner "$ws/backup.sh"
chmod 755 "$ws/backup.sh"
cat > /etc/systemd/system/sd-backup.service <<'UNIT'
[Unit]
Description=Linux Course notes backup

[Service]
Type=oneshot
User=learner
ExecStart=/home/learner/lessons/timers/backup.sh
UNIT
systemctl daemon-reload
