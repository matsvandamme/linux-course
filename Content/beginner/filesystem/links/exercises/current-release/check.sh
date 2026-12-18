set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
app=$LEARNER_HOME/lessons/links/app
link=$app/current
record=/var/lib/linuxcourse/links-current-release

[ -f "$record" ] || fail "The releases aren't set up. Use Reset Lesson to build them."
newest=$(cat "$record")

if [ ! -L "$link" ]; then
    [ -e "$link" ] && fail "app/current exists but is a real file or folder, not a symbolic link. Remove it and use ln -s."
    [ -L "$LEARNER_HOME/lessons/links/current" ] && fail "Your link is ~/lessons/links/current, one level too high. It belongs inside ~/lessons/links/app."
    fail "There's no symbolic link called current in ~/lessons/links/app yet."
fi
stored=$(readlink "$link")
[ -e "$link" ] || fail "current is broken: it contains \"$stored\", which doesn't exist when read from inside app/. Remove it and write the path as seen from app/."
target=$(readlink -f "$link")
if [ "$target" = "$app/releases/$newest" ]; then
    case "$stored" in
        /*) pass "current leads to $newest. It works; a relative target (releases/$newest) would keep working if app/ were moved." ;;
        *) pass "current -> $stored, the newest release. Updating a link like this is how many deployments switch versions." ;;
    esac
fi
case "$target" in
    "$app"/releases/release-*) fail "current points to $(basename "$target"), but there's a newer release. Remove the link with rm and point it at the newest." ;;
esac
fail "current points to $(pretty_path "$target"), not to a release in app/releases."
