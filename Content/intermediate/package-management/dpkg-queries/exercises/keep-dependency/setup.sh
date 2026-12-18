set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace dpkg-queries
# Leave libtext-charwidth-perl behind as an automatically installed orphan:
# install cowsay (which depends on it), then remove cowsay again.
export DEBIAN_FRONTEND=noninteractive
case $(dpkg-query -W -f='${db:Status-Abbrev}' libtext-charwidth-perl 2>/dev/null || true) in
    ii*) ;;
    *) apt-get install -y -q --no-install-recommends cowsay >/dev/null 2>&1 ;;
esac
apt-get purge -y -q cowsay >/dev/null 2>&1
apt-mark auto libtext-charwidth-perl >/dev/null
