set -euo pipefail
rule=/home/learner/lessons/udev/70-hw-course.rules
sed -i 's/^SUBSYSTEM=.*/SUBSYSTEM=="block", KERNEL=="vda", SYMLINK+="course-disk"/' "$rule"
udevadm verify --no-summary "$rule"
