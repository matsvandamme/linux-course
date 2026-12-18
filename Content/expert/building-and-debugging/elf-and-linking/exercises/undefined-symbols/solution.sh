set -euo pipefail
cd /home/learner/lessons/elf-and-linking/needs
nm -u plugin.o | awk '{ print $NF }' > undefined.txt
