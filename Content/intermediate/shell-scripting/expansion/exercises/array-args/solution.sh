set -euo pipefail
f=/home/learner/lessons/expansion/args.sh
cat > "$f" <<'SCRIPT'
#!/bin/bash
# args.sh ARG...: count, last argument, then every argument in brackets.
args=("$@")
printf 'count=%s\n' "${#args[@]}"
printf 'last=%s\n' "${args[-1]}"
printf '[%s]\n' "${args[@]}"
SCRIPT
chmod +x "$f"
