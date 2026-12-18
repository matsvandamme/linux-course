set -euo pipefail
f=/home/learner/lessons/loops/linestats.sh
cat > "$f" <<'SCRIPT'
#!/bin/bash
# linestats.sh FILE: count lines and blank lines, and find the longest line.
file=${1:?usage: linestats.sh FILE}
if [[ ! -r $file ]]; then
    echo "linestats.sh: cannot read $file" >&2
    exit 1
fi
lines=0 blank=0 longest=0
while IFS= read -r line || [[ -n $line ]]; do
    (( lines += 1 ))
    [[ -z $line ]] && (( blank += 1 ))
    (( ${#line} > longest )) && longest=${#line}
done < "$file"
echo "lines=$lines blank=$blank longest=$longest"
SCRIPT
chmod +x "$f"
