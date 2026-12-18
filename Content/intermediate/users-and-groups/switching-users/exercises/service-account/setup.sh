set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace switching-users
install -d -o root -g root -m 0755 /srv/switch-users
install -d -o www-data -g www-data -m 0755 /srv/switch-users/site
