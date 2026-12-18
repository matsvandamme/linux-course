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

rc=$LEARNER_HOME/.inputrc
[ -f "$rc" ] || fail "There's no ~/.inputrc yet. Create it in your home directory."

setting=$(in_new_shell -ic 'bind -v' | awk '$2 == "completion-ignore-case" { print $3 }')
if [ "$setting" != on ]; then
    if grep -qi 'completion-ignore-case' "$rc"; then
        fail "~/.inputrc mentions completion-ignore-case, but new shells still have it off. Check the line: set completion-ignore-case on."
    fi
    fail "~/.inputrc exists, but new shells still have completion-ignore-case off."
fi
# "\e[1~" for beginning-of-line comes only from /etc/inputrc, not from readline's defaults.
case $(in_new_shell -ic 'bind -q beginning-of-line') in
    *'"\e[1~"'*) ;;
    *) fail "Case is ignored now, but the settings from /etc/inputrc are gone: readline reads ~/.inputrc *instead of* it. Start ~/.inputrc with \$include /etc/inputrc." ;;
esac
pass "Completion ignores case in every new shell, and /etc/inputrc's key bindings are still there."
