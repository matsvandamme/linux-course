set -euo pipefail
{
    findmnt -n -o FSTYPE /
    findmnt -n -o FSTYPE -T /home/learner
} > /home/learner/lessons/overview/fstypes.txt
