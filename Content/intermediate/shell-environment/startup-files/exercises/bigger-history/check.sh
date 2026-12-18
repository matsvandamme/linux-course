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

login=$(in_new_shell -lic 'echo "${HISTSIZE-unset}"')
plain=$(in_new_shell -ic 'echo "${HISTSIZE-unset}"')

[ "$login" = 5000 ] && [ "$plain" = 5000 ] && pass "Login and non-login shells both remember 5000 commands, because both end up reading ~/.bashrc."
[ "$login" = 5000 ] && fail "Login shells get 5000, but a plain bash, which isn't a login shell, still has $plain. Only login shells read ~/.profile; ~/.bashrc is read by every interactive shell."
[ "$plain" = 5000 ] && fail "A plain bash gets 5000, but login shells have $login. Something in ~/.profile sets HISTSIZE again after it reads ~/.bashrc."
fail "New interactive shells still have HISTSIZE=$plain. Change it in ~/.bashrc."
