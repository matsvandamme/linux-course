set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh

# Windows of the session named exactly "lab" (the = prefix turns off prefix matching).
windows=$(runuser -u "$LEARNER" -- tmux list-windows -t '=lab' -F '#{window_name}	#{window_panes}' 2>/dev/null)
[ -n "$windows" ] || fail "There's no tmux session called lab yet. Start one with tmux new -s lab."

count=$(printf '%s\n' "$windows" | awk 'END { print NR }')
logs=$(printf '%s\n' "$windows" | awk -F '\t' '$1 == "logs" && $2 > max { max = $2 } END { print max + 0 }')
[ "$count" -ge 2 ] || fail "lab has only one window. Create another with Control-B, then c."
[ "$logs" -gt 0 ] || fail "lab has $count windows, but none is called logs. Rename one with Control-B, then a comma."
[ "$logs" -ge 2 ] || fail "The logs window has a single pane. Split it with Control-B, then % (or \")."
pass "lab has $count windows, and logs is split into $logs panes. That's the whole tmux hierarchy: session, windows, panes."
