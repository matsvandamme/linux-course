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

# Expand the prompt the way bash would draw it, in /usr/share/doc, and judge what it shows.
# Inside the expansion, \[ and \] have become the bytes \001 and \002.
judge_prompt() {
    local raw=$1 visible esc=$'\e' sgr=$'\e\\[[0-9;]*m'
    [ -n "$raw" ] || { printf '%s\n' "New shells have an empty prompt."; return 1; }
    visible=$(printf '%s' "$raw" | LC_ALL=C sed 's/\x01[^\x02]*\x02//g')
    case $visible in *"$esc"*)
        printf '%s\n' "The prompt has colour codes outside \\[ \\]. readline then counts them as visible characters and wraps long lines in the wrong place. Wrap each code in \\[ and \\]."; return 1 ;;
    esac
    case $visible in *learner*) ;; *)
        printf '%s\n' "The prompt in new shells (\"$visible\") doesn't show your user name. Use \\u."; return 1 ;;
    esac
    case $visible in *"/usr/share/doc"*)
        printf '%s\n' "In /usr/share/doc the prompt shows the whole path. Use \\W instead of \\w to show only the last part."; return 1 ;;
    esac
    case $visible in *doc*) ;; *)
        printf '%s\n' "In /usr/share/doc the prompt (\"$visible\") doesn't show the directory name doc. Use \\W."; return 1 ;;
    esac
    case $visible in *'$ ') ;; *)
        printf '%s\n' "The prompt should end with \\\$ and a space, so it shows \$ for you and # for root."; return 1 ;;
    esac
    [[ $raw =~ $sgr ]] || { printf '%s\n' "The prompt has no colour yet. Put \\[\\e[1;32m\\] before \\u and \\[\\e[0m\\] after it."; return 1; }
    return 0
}

plain=$(in_new_shell -ic 'cd /usr/share/doc && printf "%s" "${PS1@P}"')
login=$(in_new_shell -lic 'cd /usr/share/doc && printf "%s" "${PS1@P}"')

if plain_msg=$(judge_prompt "$plain"); then
    login_msg=$(judge_prompt "$login") && pass "New shells show your coloured prompt, and the codes are wrapped in \\[ \\], so line editing stays accurate."
    fail "A plain bash shows your prompt, but login shells don't. Something in ~/.profile changes PS1 again."
fi
judge_prompt "$login" >/dev/null && fail "Login shells show your prompt, but a plain bash doesn't. Set PS1 in ~/.bashrc, which every interactive shell reads."
fail "$plain_msg"
