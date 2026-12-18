set -euo pipefail
cd /home/learner/lessons/text-tools
# The pipeline from the lesson. awk reads all its input, so no command in front gets SIGPIPE.
ip=$(cut -d ' ' -f 1 access.log | sort | uniq -c | sort -n -r | awk 'NR == 1 { print $2 }')
[ -n "$ip" ]
touch "$ip"
