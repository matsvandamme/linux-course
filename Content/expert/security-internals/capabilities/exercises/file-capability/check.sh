set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/capabilities/tool
record=/var/lib/linuxcourse/si-capabilities-tool
[ -f "$record" ] && [ -x "$ws/tool" ] || fail "The tool program isn't set up. Use Reset Lesson to create it."
variant=$(cat "$record")
cap=cap_$variant

# Put the things the tool touches back into their starting state before every run.
prepare() {
    case $variant in
    chown) rm -f "$ws/target.txt"; printf 'a file that tool wants to give away\n' > "$ws/target.txt"; chown learner:learner "$ws/target.txt" ;;
    fowner) chmod 644 /opt/si-capabilities/notes.txt ;;
    esac
}
cleanup() { prepare; }

got=$(getcap "$ws/tool" 2>/dev/null | awk '{ $1 = ""; sub(/^ /, ""); print }')
if [ -z "$got" ]; then
    prepare
    fail "tool has no file capability yet. Run it, read the error, and find the capability that allows that operation."
fi
if [ "$got" != "$cap=ep" ]; then
    fail "tool has \"$got\". It needs exactly one capability, with the effective and permitted flags (=ep); check the operation it fails at."
fi

prepare
if ! runuser -u learner -- "$ws/tool" >/dev/null 2>&1; then
    cleanup
    fail "tool has $got but still fails when you run it. Run it yourself and read the message."
fi
cleanup

# A plain copy drops the file capability, so it must fail again.
tmp=$(mktemp -d)
chmod 755 "$tmp"
cp "$ws/tool" "$tmp/tool-copy"
prepare
if runuser -u learner -- "$tmp/tool-copy" >/dev/null 2>&1; then
    rm -rf "$tmp"; cleanup
    fail "A copy of tool without the capability works too, so the operation never needed it."
fi
rm -rf "$tmp"; cleanup
pass "tool carries exactly $got, and a plain copy (which loses it) fails. That is one narrow privilege instead of all of root."
