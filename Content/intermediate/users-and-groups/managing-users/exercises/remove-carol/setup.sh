set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace managing-users
getent passwd carol >/dev/null || useradd -m -s /bin/bash -c "Carol Example" carol
install -d -o carol -g carol /home/carol
printf 'Quarterly notes nobody will miss.\n' > /home/carol/notes.txt
chown carol:carol /home/carol/notes.txt
