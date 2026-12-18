set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/beyond-apt
bin=/usr/local/bin/rot13
record=/var/lib/linuxcourse/beyond-apt-build

[ -f "$record" ] || fail "The source tarball isn't set up. Use Reset Lesson to create it."
if [ ! -e "$bin" ]; then
    for other in /usr/bin/rot13 "$LEARNER_HOME/.local/bin/rot13"; do
        [ -e "$other" ] && fail "rot13 is installed as $other. This exercise wants it under /usr/local: install with PREFIX=/usr/local."
    done
    [ -x "$ws/rot13-1.0/rot13" ] && fail "rot13 is built in rot13-1.0. Now install it with sudo make install."
    [ -d "$ws/rot13-1.0" ] && fail "The source is unpacked. Next, build it with make inside rot13-1.0."
    fail "There's no $bin yet. Start by unpacking rot13-1.0.tar.gz with tar."
fi
[ -x "$bin" ] || fail "$bin exists but isn't executable."
out=$(printf 'Uryyb\n' | runuser -u learner -- "$bin" 2>/dev/null)
[ "$out" = Hello ] || fail "$bin runs, but doesn't turn Uryyb into Hello. Is it the program from rot13-1.0.tar.gz?"
expected="rot13 1.0 (build $(cat "$record"))"
[ "$(runuser -u learner -- "$bin" --version 2>/dev/null)" = "$expected" ] \
    || fail "$bin isn't built from this lesson's rot13-1.0.tar.gz. Build and install that one."
pass "rot13 is installed in /usr/local/bin. dpkg -S $bin finds nothing: no package manager knows about it."
