set -euo pipefail
ip=$(getent ahostsv4 peer | awk '!d { print $1; d = 1 }')
[ -n "$ip" ]
echo "$ip intranet.course.test" | sudo tee -a /etc/hosts > /dev/null
