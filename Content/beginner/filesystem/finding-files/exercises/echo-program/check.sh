set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
link=$LEARNER_HOME/lessons/finding-files/echo-program
program=$(readlink -f /usr/bin/echo)

if [ ! -L "$link" ]; then
    [ -e "$link" ] && fail "echo-program exists but isn't a symbolic link. Remove it and create it with ln -s."
    fail "There's no symbolic link called echo-program in ~/lessons/finding-files yet."
fi
stored=$(readlink "$link")
[ -e "$link" ] || fail "echo-program is broken: it points to \"$stored\", which doesn't exist. Use the full path that which or type -a prints."
[ "$(readlink -f "$link")" = "$program" ] && pass "echo-program -> $stored, the program file. When you type echo, though, bash runs its builtin."
fail "echo-program points to $stored, which isn't the echo program. Ask type -a echo where the program lives."
