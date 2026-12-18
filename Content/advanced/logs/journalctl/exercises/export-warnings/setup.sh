set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace journalctl

# A "nightly backup" that logs at several priorities on stdout (the <N> prefixes set the level),
# then fails. Running it fills the journal with real entries, from the service and from systemd.
cat > /etc/systemd/system/logs-backup.service <<'UNIT'
[Unit]
Description=Nightly backup (Logs lesson demo)

[Service]
Type=oneshot
SyslogIdentifier=backup
ExecStart=/bin/bash -c 'echo "<6>Backup of /srv/data started"; echo "<5>Found 1532 files to copy"; echo "<4>Only 9%% free space left on /backup"; echo "<3>Cannot copy /srv/data/app.db: Permission denied"; sleep 0.5; exit 1'
UNIT
systemctl daemon-reload
systemctl start logs-backup.service >/dev/null 2>&1 || true
# Forget the failed state so the system doesn't stay "degraded"; the journal keeps the entries.
systemctl reset-failed logs-backup.service 2>/dev/null || true
