set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
pkg=libtext-charwidth-perl

case $(dpkg-query -W -f='${db:Status-Abbrev}' "$pkg" 2>/dev/null) in
    ii*) ;;
    *) fail "$pkg isn't installed any more. Perhaps autoremove took it? Use Reset Lesson to bring it back, then mark it first." ;;
esac
if [ "$(apt-mark showmanual "$pkg")" = "$pkg" ]; then
    pass "$pkg is marked manual now, so apt autoremove will leave it alone."
fi
fail "$pkg is still marked as automatically installed, so apt autoremove would remove it."
