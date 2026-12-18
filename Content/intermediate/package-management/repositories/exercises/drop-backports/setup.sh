set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace repositories
# Keep a pristine copy of Ubuntu's sources file so reset.sh can restore it.
install -d -m 700 /var/lib/linuxcourse
backup=/var/lib/linuxcourse/ubuntu.sources.orig
[ -f "$backup" ] || install -m 600 /etc/apt/sources.list.d/ubuntu.sources "$backup"
