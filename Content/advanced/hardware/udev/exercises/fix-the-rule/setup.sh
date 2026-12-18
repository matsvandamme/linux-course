set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace udev
rule=$LEARNER_HOME/lessons/udev/70-hw-course.rules
# Keep the learner's edits if the file already exists (setup must be idempotent).
if [ ! -e "$rule" ]; then
    cat > "$rule" <<'RULE'
# Give the virtio disk vda an extra name, /dev/course-disk.
# This rule has three mistakes. udevadm verify finds them one at a time.
SUBSYSTEM="block", KERNEL=="vda" SYMLINK=="course-disk"
RULE
    chown learner:learner "$rule"
fi
