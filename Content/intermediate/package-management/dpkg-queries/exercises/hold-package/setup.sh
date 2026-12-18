set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace dpkg-queries
case $(dpkg-query -W -f='${db:Status-Abbrev}' sl 2>/dev/null || true) in
    ii*) ;;
    *) DEBIAN_FRONTEND=noninteractive apt-get install -y -q --no-install-recommends sl >/dev/null 2>&1 ;;
esac
