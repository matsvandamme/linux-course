set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
dir=$LEARNER_HOME/lessons/getting-help/builtins

missing=()
for name in cd pwd echo; do
    [ -e "$dir/$name" ] || missing+=("$name")
done
wrong=()
[ -e "$dir/ls" ] && wrong+=("ls (an alias for the ls program)")
[ -e "$dir/cat" ] && wrong+=("cat (a program in /usr/bin)")

if [ ${#wrong[@]} -gt 0 ]; then
    fail "Not builtins: ${wrong[*]}. Remove those files with rm and look at type's answer again."
fi
if [ ${#missing[@]} -eq 0 ]; then
    pass "cd, pwd and echo are built into bash."
fi
if [ ${#missing[@]} -lt 3 ]; then
    fail "Good so far. One or more builtins is still missing: run type on all five names again."
fi
fail "The builtins folder is still empty. Run type cd ls pwd echo cat to start."
