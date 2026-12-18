set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh

# The learner's tmux server, asked as the learner (its socket is /tmp/tmux-1000/default).
sessions=$(runuser -u "$LEARNER" -- tmux list-sessions -F '#{session_name}	#{session_attached}' 2>/dev/null)
[ -n "$sessions" ] || fail "No tmux sessions are running. Start one called work with tmux new -s work."

attached=$(printf '%s\n' "$sessions" | awk -F '\t' '$1 == "work" { print $2 }')
if [ -z "$attached" ]; then
    names=$(printf '%s\n' "$sessions" | awk -F '\t' '{ printf "%s%s", sep, $1; sep = ", " }')
    fail "tmux is running sessions called: $names. None is called work; rename one with tmux rename-session, or start a new one with tmux new -s work."
fi
[ "$attached" -gt 0 ] && fail "The session work exists, but a client is still attached to it. Detach with Control-B, then d, and check again."
pass "work is running detached. Its shells keep going until you reattach with tmux attach -t work."
