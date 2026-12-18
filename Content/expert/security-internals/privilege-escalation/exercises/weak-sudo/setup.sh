set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace privilege-escalation
record=/var/lib/linuxcourse/si-priv-sudo
install -d -m 700 /var/lib/linuxcourse
if [ -f "$record" ] && [ -f /etc/sudoers.d/si-ops ]; then exit 0; fi

for u in si-dev si-ops; do
    getent passwd "$u" >/dev/null || useradd -M -s /bin/bash "$u"
done

install -d -m 777 /opt/si-bin
chmod 777 /opt/si-bin
cat > /usr/local/bin/si-report <<'SH'
#!/bin/bash
# Disk report for the operations team. Runs as root through sudo.
df -h /
SH
chown root:root /usr/local/bin/si-report
chmod 755 /usr/local/bin/si-report

tools=(/usr/bin/find /usr/bin/less /usr/bin/vim.basic /usr/bin/tar /usr/bin/env)
tool=${tools[$(( RANDOM % 5 ))]}
cat > /etc/sudoers.d/si-ops <<RULES
# si-dev needs to look at application files (ticket 4711).
si-dev ALL=(root) NOPASSWD: $tool

# si-ops may run the disk report.
si-ops ALL=(root) NOPASSWD: /usr/local/bin/si-report
Defaults:si-ops secure_path="/opt/si-bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin"
RULES
chown root:root /etc/sudoers.d/si-ops
chmod 0440 /etc/sudoers.d/si-ops
visudo -cq
printf '%s\n' "$tool" > "$record"
chmod 600 "$record"
