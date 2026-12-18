set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
dir=$LEARNER_HOME/lessons/working-faster/stamps

count=$(find "$dir" -maxdepth 1 -type f -name 'stamp-*' 2>/dev/null | wc -l)
[ "$count" -ge 2 ] && pass "$count stamps, each with its own time. History did the retyping."
[ "$count" -eq 1 ] && fail "One stamp so far. Now bring the same command back with the Up arrow or !! and run it again."
[ -e "$dir/stamp-" ] && fail "A file called stamp- has no time in its name. Copy the command exactly, including \$(date +%s%N)."
fail "No stamps yet. Run the touch command from the exercise first."
