set -euo pipefail
dir=/home/learner/lessons/getting-help/builtins
for name in cd ls pwd echo cat; do
    if [ "$(bash -ic "type -t $name" 2>/dev/null)" = builtin ]; then
        touch "$dir/$name"
    fi
done
