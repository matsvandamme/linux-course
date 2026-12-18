set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/sysctl
rec=/var/lib/linuxcourse/kb-sysctl-params

[ -s "$rec" ] || fail "The exercise isn't set up. Use Reset Lesson to start it again."
[ -f "$ws/values.txt" ] || fail "There's no values.txt in ~/lessons/sysctl yet."

norm() { tr -s '[:space:]' ' ' | sed 's/^ //; s/ $//'; }

missing=
while IFS= read -r key; do
    [ -n "$key" ] || continue
    live=$(sysctl -n "$key" 2>/dev/null | norm)
    line=$(awk -F' *= *' -v k="$key" '$1 == k { print substr($0, index($0, "=") + 1); exit }' "$ws/values.txt" | norm)
    if [ -z "$line" ]; then
        missing="$missing $key"
        continue
    fi
    [ "$line" = "$live" ] || fail "values.txt has a different value for $key than the kernel holds right now. Run sysctl on it again."
done < "$rec"

if [ -n "$missing" ]; then
    if ! grep -q ' = ' "$ws/values.txt"; then
        fail "values.txt has no \"name = value\" lines. Run sysctl without -n so it prints the names too."
    fi
    fail "values.txt is missing a line for:$missing (use the dotted name, as sysctl prints it)."
fi
pass "All three values match /proc/sys. sysctl turned the slash form into the dotted name for you."
