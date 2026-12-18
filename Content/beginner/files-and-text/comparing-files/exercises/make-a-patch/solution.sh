set -euo pipefail
cd /home/learner/lessons/comparing-files
# diff exits 1 when the files differ, which is the whole point here.
diff -u motd.orig motd > motd.patch || [ $? -eq 1 ]
