set -euo pipefail
f=/home/learner/lessons/loops/retry.sh
cat > "$f" <<'SCRIPT'
#!/bin/bash
# retry.sh MAX COMMAND [ARG...]: run COMMAND until it succeeds, at most MAX times.
max=${1:?usage: retry.sh MAX COMMAND [ARG...]}
shift
for (( attempt = 1; attempt <= max; attempt++ )); do
    echo "attempt $attempt"
    if "$@"; then
        exit 0
    fi
done
exit 1
SCRIPT
chmod +x "$f"
