set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace apt-basics
# Leave figlet removed but not purged (state "rc"), with its conffile still in /etc.
status=$(dpkg-query -W -f='${db:Status-Abbrev}' figlet 2>/dev/null || true)
case "$status" in
    rc*) ;;
    *)
        export DEBIAN_FRONTEND=noninteractive
        apt-get install -y -q --no-install-recommends figlet >/dev/null 2>&1
        apt-get remove -y -q figlet >/dev/null 2>&1
        ;;
esac
