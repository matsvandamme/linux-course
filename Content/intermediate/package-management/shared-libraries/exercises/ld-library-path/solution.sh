set -euo pipefail
ws=/home/learner/lessons/shared-libraries
LD_LIBRARY_PATH=$ws/oracle/lib "$ws/oracle/bin/pm-oracle" > "$ws/oracle.txt"
