set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh

# Runs a command in a brand-new bash started as the learner, with a clean environment like the
# app's terminal, and prints only that command's output (startup noise is cut away).
# $1 is -lic (interactive login shell), -ic (interactive, not login) or -lc (login, not interactive).
in_new_shell() {
    (cd / && timeout 10 runuser -u "$LEARNER" -- env -i HOME="$LEARNER_HOME" TERM=xterm-256color LANG=C.UTF-8 \
        PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin \
        bash "$1" -c "echo @@LC-BEGIN@@; $2; echo; echo @@LC-END@@" </dev/null 2>/dev/null) \
        | awk '/^@@LC-END@@$/ { on = 0 } on { print } /^@@LC-BEGIN@@$/ { on = 1 }'
}

kind=$(in_new_shell -lic 'type -t mkcd')
case $kind in
    function) ;;
    alias) fail "mkcd is an alias in new shells. An alias can't use its argument twice, in mkdir and in cd; write a function." ;;
    file) fail "mkcd is a program file. It runs in a child process, so its cd can't move your shell. Make it a function in ~/.bash_aliases or ~/.bashrc." ;;
    ?*) fail "In new shells, mkcd is a $kind, not a function." ;;
    *) fail "New shells don't know mkcd yet. Define the function in ~/.bash_aliases or ~/.bashrc." ;;
esac

# Try the function in a scratch folder: a nested name first, then one with a space.
base=$LEARNER_HOME/lessons/aliases-and-functions/.mkcd-check-$$
install -d -o "$LEARNER" -g "$LEARNER" "$base"
trap 'rm -rf -- "$base"' EXIT

got=$(in_new_shell -lic "cd '$base' && mkcd one/two && pwd")
if [ "$got" != "$base/one/two" ]; then
    [ -d "$base/one/two" ] && fail "mkcd one/two created the folders but didn't move into them. End the function with cd \"\$1\"."
    [ -d "$base/one" ] && fail "mkcd one/two created only one/. Give mkdir the -p option so it creates missing parents too."
    fail "mkcd one/two didn't create one/two. When one/ doesn't exist yet, mkdir needs -p to create the parent too; try it yourself and read any error."
fi
got=$(in_new_shell -lic "cd '$base' && mkcd 'my notes/2026' && pwd")
if [ "$got" != "$base/my notes/2026" ]; then
    fail "mkcd works for one/two, but a name with a space, like \"my notes/2026\", got split in two. Put \$1 in double quotes."
fi
pass "mkcd creates the folders and moves your shell into them. Only a function can do that: it runs inside your shell."
