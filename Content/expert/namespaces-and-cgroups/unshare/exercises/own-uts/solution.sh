set -euo pipefail
name=$(cat /home/learner/lessons/unshare/uts-hostname.txt)
setsid sudo unshare --uts --fork sh -c "hostname '$name'; exec sleep 3600" </dev/null >/dev/null 2>&1 &
sleep 1
