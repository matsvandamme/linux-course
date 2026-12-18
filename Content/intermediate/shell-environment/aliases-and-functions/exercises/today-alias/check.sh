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

kind=$(in_new_shell -lic 'type -t today')
case $kind in
    alias)
        before=$(date +%F)
        got=$(in_new_shell -lic 'today')
        after=$(date +%F)
        if [ "$got" != "$before" ] && [ "$got" != "$after" ]; then
            fail "today is an alias in new shells, but it printed \"$got\" instead of today's date as YYYY-MM-DD. Check its text with alias today."
        fi
        if ! grep -Eq '^[[:space:]]*alias[[:space:]]+today=' "$LEARNER_HOME/.bash_aliases" 2>/dev/null; then
            pass "Every new shell has today. Next time, try ~/.bash_aliases: Ubuntu's ~/.bashrc loads it, and it keeps your additions in one place."
        fi
        pass "Every new shell loads today from ~/.bash_aliases, which Ubuntu's ~/.bashrc sources."
        ;;
    function)
        fail "today is a function in new shells. It works, but this exercise asks for an alias: alias today='...'." ;;
    file|builtin|keyword)
        fail "In new shells, today is a $kind, not an alias. Define the alias in ~/.bash_aliases." ;;
esac
if grep -q 'today' "$LEARNER_HOME/.bash_aliases" 2>/dev/null; then
    fail "~/.bash_aliases mentions today, but new shells don't have the alias. Check the line: alias today='date +%F', with no spaces around =."
fi
fail "New shells don't know today yet. Add the alias to ~/.bash_aliases; typing it at the prompt only lasts until the shell exits."
