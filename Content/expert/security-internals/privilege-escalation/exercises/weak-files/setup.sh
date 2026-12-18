set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace privilege-escalation
record=/var/lib/linuxcourse/si-priv-files
install -d -m 700 /var/lib/linuxcourse
if [ -f "$record" ] && [ -f /etc/profile.d/si-env.sh ]; then exit 0; fi

# 1. A setuid-root copy of a program that can run other programs, under a harmless-looking name.
tools=(find env tar vim.basic)
names=(si-fileutil si-lister si-sweep)
tool=${tools[$(( RANDOM % 4 ))]}
name=${names[$(( RANDOM % 3 ))]}
install -d -m 755 /opt/si-tools
install -m 4755 -o root -g root "$(command -v "$tool")" "/opt/si-tools/$name"

# 2. A setgid copy of cat: group "shadow" may read /etc/shadow.
install -d -m 755 /var/lib/si-spool
install -m 2755 -o root -g shadow /usr/bin/cat /var/lib/si-spool/si-viewer

# 3. A world-writable file in /etc that every login shell, root's included, runs.
printf '# si-env: shared settings\nexport SI_ENV=prod\n' > /etc/profile.d/si-env.sh
chown root:root /etc/profile.d/si-env.sh
chmod 0666 /etc/profile.d/si-env.sh

{
    echo "tool=/opt/si-tools/$name"
    echo "viewer=/var/lib/si-spool/si-viewer"
    echo "sha=$(sha256sum /etc/profile.d/si-env.sh | awk '{ print $1 }')"
} > "$record"
chmod 600 "$record"
