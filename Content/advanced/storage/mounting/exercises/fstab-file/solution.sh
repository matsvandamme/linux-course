set -euo pipefail
ws=/home/learner/lessons/mounting
cat > "$ws/fstab" <<TABLE
# <file system>   <mount point>   <type>  <options>   <dump>  <pass>
cache   $ws/cache   tmpfs   size=32m,noexec,nosuid,nodev   0  0
$ws/library   $ws/mirror   none   bind,ro   0  0
TABLE
