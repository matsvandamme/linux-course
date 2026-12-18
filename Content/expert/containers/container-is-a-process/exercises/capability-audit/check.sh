set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh

rec=/var/lib/linuxcourse/containers/cap-list
answer=$LEARNER_HOME/lessons/container-is-a-process/allowed.txt
[ -f "$rec" ] || fail "The exercise isn't set up. Use Reset Lesson to prepare it."
[ -f "$answer" ] || fail "~/lessons/container-is-a-process/allowed.txt doesn't exist yet. Write the capabilities your container holds into it, one per line."

# What the container really holds: the bounding set of its first process.
mask=$(awk '/^CapBnd/ { print $2 }' /proc/1/status)
held=$(capsh --decode="$mask" 2>/dev/null | cut -d= -f2 | tr ',' '\n')
[ -n "$held" ] || fail "I couldn't read the container's capabilities just now. Try Check again."

normalise() { tr '[:upper:]' '[:lower:]' | tr -d '[:blank:]\r' | grep -v '^$' | awk '{ if ($0 !~ /^cap_/) $0 = "cap_" $0; print }' | sort -u; }
want=$(grep -Fx -f <(printf '%s\n' "$held") "$rec" | sort -u)
given=$(normalise < "$answer")

[ -n "$given" ] || fail "allowed.txt is empty. List the names from caps.txt that your container's bounding set contains."
extra=$(comm -13 <(printf '%s\n' "$want") <(printf '%s\n' "$given") | head -n 1)
missing=$(comm -23 <(printf '%s\n' "$want") <(printf '%s\n' "$given") | head -n 1)
if [ -n "$extra" ]; then
    fail "$extra is in your list, but the container's bounding set doesn't hold it. Decode CapBnd in /proc/1/status with capsh --decode."
fi
if [ -n "$missing" ]; then
    fail "Your list is missing a capability the container does hold. Compare every line of caps.txt with the decoded CapBnd."
fi
pass "Right: $(printf '%s\n' "$want" | wc -l) of the 6 are in Docker's default set. The other three are why this container can't mount or trace."
