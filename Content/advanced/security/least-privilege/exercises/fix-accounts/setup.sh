set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace least-privilege
record=/var/lib/linuxcourse/security-least-privilege-accounts
install -d -m 700 /var/lib/linuxcourse

# Idempotent: keep an existing scenario.
if [ -f "$record" ]; then
    read -r impostor empty < "$record"
    if getent passwd "$impostor" >/dev/null && getent passwd "$empty" >/dev/null; then exit 0; fi
fi

# Four ordinary accounts (useradd leaves their passwords locked with "!").
for u in sec-ana sec-ben sec-cleo sec-dev; do
    getent passwd "$u" >/dev/null || useradd -m -s /bin/bash "$u"
done
# One of them gets an empty password field: anyone can become it without a password.
pool=(sec-ana sec-ben sec-cleo sec-dev)
empty=${pool[$(( RANDOM % 4 ))]}
passwd -d "$empty" >/dev/null

# A second account with UID 0: a classic backdoor, root under another name.
names=(sec-maint sec-ops2 sec-sync)
impostor=${names[$(( RANDOM % 3 ))]}
getent passwd "$impostor" >/dev/null || useradd -M -d /nonexistent -o -u 0 -g 0 -s /bin/bash "$impostor" 2>/dev/null
printf '%s %s\n' "$impostor" "$empty" > "$record"
chmod 600 "$record"
