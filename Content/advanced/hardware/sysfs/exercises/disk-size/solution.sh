set -euo pipefail
sectors=$(cat /sys/block/vda/size)
echo $(( sectors * 512 )) > /home/learner/lessons/sysfs/vda-bytes
