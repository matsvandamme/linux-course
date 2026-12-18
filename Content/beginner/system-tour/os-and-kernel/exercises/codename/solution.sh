set -euo pipefail
codename=$(grep '^VERSION_CODENAME=' /etc/os-release | cut -d= -f2)
[ -n "$codename" ]
echo "$codename" > /home/learner/lessons/os-and-kernel/codename.txt
