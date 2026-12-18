set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace least-privilege
record=/var/lib/linuxcourse/security-least-privilege-setuid
install -d -m 700 /var/lib/linuxcourse

if [ -f "$record" ] && [ -f "/usr/local/bin/$(cat "$record")" ] && [ -d /srv/sec-dropbox ]; then exit 0; fi

# A setuid-root copy of find, under an innocent-looking name: find -exec runs anything as root.
names=(sec-locate sec-scan sec-indexer)
name=${names[$(( RANDOM % 3 ))]}
install -m 4755 -o root -g root /usr/bin/find "/usr/local/bin/$name"
# A harmless neighbour, so not everything in /usr/local/bin is suspicious.
printf '#!/bin/sh\necho "Hello from $(hostname)"\n' > /usr/local/bin/sec-hello
chmod 755 /usr/local/bin/sec-hello
printf '%s\n' "$name" > "$record"
chmod 600 "$record"

# A shared upload directory that anyone can write to, without the sticky bit.
install -d -m 0777 /srv/sec-dropbox
printf 'quarterly figures\n' > /srv/sec-dropbox/report.txt
chown nobody:nogroup /srv/sec-dropbox/report.txt
chmod 0777 /srv/sec-dropbox
