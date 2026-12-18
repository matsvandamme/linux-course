set -euo pipefail
ws=/home/learner/lessons/dpkg-queries
file=$(cat "$ws/question.txt")
package=$(dpkg -S "$file" | awk -F': ' '{ print $1 }')
[ -n "$package" ]
touch "$ws/answer/$package"
