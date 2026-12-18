set -euo pipefail
f=/home/learner/lessons/expansion/parts.sh
cat > "$f" <<'SCRIPT'
#!/bin/bash
# parts.sh PATH: split a path into directory, name, base name and extension.
path=${1:?usage: parts.sh PATH}
name=${path##*/}
printf '%s\n' "${path%/*}" "$name" "${name%.*}" "${name##*.}"
SCRIPT
chmod +x "$f"
