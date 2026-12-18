set -euo pipefail
# lsblk -d: whole disks only; -n: no header; RAM disks are left out by default.
lsblk -d -n -b -o NAME,SIZE,RO | awk '$2 > 0 { print $1, ($3 == 1 ? "ro" : "rw") }' \
    > /home/learner/lessons/storage-and-power/disks.txt
