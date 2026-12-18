set -euo pipefail
f=/home/learner/lessons/conditions/filetype.sh
cat > "$f" <<'SCRIPT'
#!/bin/bash
# filetype.sh NAME: guess a file's kind from its extension, ignoring case.
case ${1,,} in
    *.jpg | *.jpeg | *.png | *.gif) echo "image" ;;
    *.txt | *.md)                   echo "text" ;;
    *.tar.gz | *.tgz | *.zip)       echo "archive" ;;
    *)                              echo "unknown" ;;
esac
SCRIPT
chmod +x "$f"
