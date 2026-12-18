set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/beyond-apt

case $(dpkg-query -W -f='${db:Status-Abbrev}' pm-greet 2>/dev/null) in
    ii*) ;;
    *)
        [ -f "$ws/pm-greet.deb" ] && fail "pm-greet.deb is built. Now install it with apt, giving the path: ./pm-greet.deb."
        [ -f "$ws/pm-greet/DEBIAN/control" ] && fail "pm-greet/DEBIAN/control exists. Next, build the package with dpkg-deb."
        fail "There's no pm-greet/DEBIAN/control yet. Start with the control file."
        ;;
esac
version=$(dpkg-query -W -f='${Version}' pm-greet)
[ "$version" = 1.0 ] || fail "pm-greet is installed, but with version $version instead of 1.0."
[ -x /usr/bin/pm-greet ] || fail "pm-greet is installed, but /usr/bin/pm-greet isn't there. Is the script at pm-greet/usr/bin/pm-greet in your tree?"
owner=$(stat -c %U /usr/bin/pm-greet)
[ "$owner" = root ] || fail "/usr/bin/pm-greet is owned by $owner, because the files were packed with your own user ID. Rebuild with dpkg-deb --root-owner-group, then reinstall with sudo apt install --reinstall ./pm-greet.deb."
pass "pm-greet 1.0 is installed, and dpkg knows every file it owns: try dpkg -L pm-greet."
