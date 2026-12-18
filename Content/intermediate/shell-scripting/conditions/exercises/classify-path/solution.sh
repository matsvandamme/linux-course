set -euo pipefail
f=/home/learner/lessons/conditions/classify.sh
cat > "$f" <<'SCRIPT'
#!/bin/bash
# classify.sh PATH: say what kind of thing PATH is.
if [ $# -ne 1 ]; then
    echo "usage: classify.sh PATH" >&2
    exit 2
fi
path=$1
if [[ ! -e $path ]]; then
    echo "missing"
    exit 1
elif [[ -d $path ]]; then
    echo "directory"
elif [[ -f $path && ! -s $path ]]; then
    echo "empty"
elif [[ -f $path ]]; then
    echo "file"
else
    echo "other"
fi
SCRIPT
chmod +x "$f"
