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

exported=$(in_new_shell -lc 'printenv EDITOR')
case ${exported##*/} in
    nano|vim|vi|vim.basic)
        pass "A new login shell exports EDITOR=$exported, so every program started from it, like crontab -e, knows your editor." ;;
    ?*)
        fail "A new login shell exports EDITOR=$exported. Use nano (or vim) as the value." ;;
esac
[ -n "$(in_new_shell -lc 'echo "${EDITOR-}"')" ] && fail "A new login shell sets EDITOR, but doesn't export it, so programs started from the shell never see it. Add export."
[ -n "$(in_new_shell -lic 'printenv EDITOR')" ] && fail "Interactive shells get EDITOR, but a non-interactive login shell doesn't: ~/.bashrc stops early in those. Environment variables belong in ~/.profile."
fail "A new login shell has no EDITOR yet. Add an export line to the end of ~/.profile."
