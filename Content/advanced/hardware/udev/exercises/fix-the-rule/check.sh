set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
rule=$LEARNER_HOME/lessons/udev/70-hw-course.rules

[ -f "$rule" ] || fail "~/lessons/udev/70-hw-course.rules is missing. Use Reset Lesson to get it back."
if ! errors=$(runuser -u "$LEARNER" -- udevadm verify --no-summary "$rule" 2>&1); then
    first=$(printf '%s\n' "$errors" | head -n 1)
    fail "udevadm verify still complains: ${first#"$rule":}"
fi

# The rule must still do its job: match block device vda and add the symlink course-disk.
line=$(grep -v -E '^[[:space:]]*(#|$)' "$rule" | grep -E '(^|[ ,])KERNEL=="vda"' | head -n 1)
[ -n "$line" ] || fail "The file is valid now, but no rule matches KERNEL==\"vda\" any more. Fix the mistakes without removing what the rule is for."
printf '%s\n' "$line" | grep -E '(^|[ ,])SUBSYSTEM=="block"' >/dev/null \
    || fail "The rule no longer checks that the device is a block device. Keep the SUBSYSTEM match, with the right operator."
printf '%s\n' "$line" | grep -E '(^|[ ,])SYMLINK\+?="course-disk"' >/dev/null \
    || fail "The rule doesn't add the symlink course-disk. Assigning needs = or +=, not ==."
pass "The rule is valid and does what its comment says: matches with ==, adds a link with +=, keys separated by commas."
