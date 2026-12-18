set -euo pipefail
# Undo what the udev lesson can change outside the workspace: installed practice rules, and
# links or database entries that a root `udevadm test` creates (no udev daemon runs here).
rm -f /etc/udev/rules.d/99-hw-*.rules /etc/udev/rules.d/70-hw-*.rules
rm -f /dev/main-disk /dev/course-disk
for dir in /dev/disk /dev/block; do
    [ -d "$dir" ] || continue
    find "$dir" -type l -delete
    find "$dir" -depth -type d -empty -delete
done
rm -rf /run/udev
