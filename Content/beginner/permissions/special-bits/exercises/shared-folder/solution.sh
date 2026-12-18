set -euo pipefail
dir=/home/learner/lessons/special-bits/shared
mkdir -p "$dir"
chgrp crew "$dir"
chmod 2770 "$dir"
touch "$dir/plan.txt"
