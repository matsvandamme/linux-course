set -euo pipefail
normal=$(si-idcheck | sed 's/.*euid=//')
confined=$(setpriv --no-new-privs si-idcheck | sed 's/.*euid=//')
echo "$normal $confined" > /home/learner/lessons/seccomp/nnp.txt
