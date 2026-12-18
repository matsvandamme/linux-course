set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh

answer=$LEARNER_HOME/lessons/container-is-a-process/overlay.txt
[ -f "$answer" ] || fail "~/lessons/container-is-a-process/overlay.txt doesn't exist yet. Create it with an upperdir= line and a layers= line."

opts=$(findmnt -no OPTIONS / 2>/dev/null)
upper=$(tr ',' '\n' <<< "$opts" | sed -n 's/^upperdir=//p')
layers=$(tr ',' '\n' <<< "$opts" | sed -n 's/^lowerdir=//p' | tr ':' '\n' | grep -c .)
[ -n "$upper" ] || fail "Odd: this container's root has no upperdir. Ask for a review of this exercise."

got_upper=$(sed -n 's/^[[:space:]]*upperdir[[:space:]]*=[[:space:]]*//p' "$answer" | head -n 1 | tr -d '[:space:]')
got_layers=$(sed -n 's/^[[:space:]]*layers[[:space:]]*=[[:space:]]*//p' "$answer" | head -n 1 | tr -d '[:space:]')
[ -n "$got_upper" ] || fail "I can't find an upperdir= line in overlay.txt. It should read upperdir=/path/on/the/VM."
[ -n "$got_layers" ] || fail "I can't find a layers= line in overlay.txt. It should read layers=N."

if [ "$got_upper" != "$upper" ]; then
    fail "\"$got_upper\" isn't this container's upperdir. Read the upperdir= option of the root mount: findmnt -no OPTIONS /, and copy it up to the next comma."
fi
case $got_layers in
    ''|*[!0-9]*) fail "layers= should be a number, but it says \"$got_layers\"." ;;
esac
if [ "$got_layers" != "$layers" ]; then
    fail "The upperdir is right, but the root has $layers lowerdir entries, not $got_layers. They're separated by colons."
fi
pass "Yes: this container's writable layer is $upper, on top of $layers read-only image layers."
