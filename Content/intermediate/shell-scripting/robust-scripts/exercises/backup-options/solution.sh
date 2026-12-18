set -euo pipefail
f=/home/learner/lessons/robust-scripts/mkbackup.sh
cat > "$f" <<'SCRIPT'
#!/bin/bash
# mkbackup.sh [-v] [-s SUFFIX] FILE...: copy each FILE to FILE plus SUFFIX (default .bak).
set -euo pipefail

usage() {
    echo "usage: mkbackup.sh [-v] [-s SUFFIX] FILE..." >&2
    exit 2
}

verbose=0
suffix=.bak
while getopts ':vs:' opt; do
    case $opt in
        v) verbose=1 ;;
        s) suffix=$OPTARG ;;
        :) echo "mkbackup.sh: option -$OPTARG needs a value" >&2; usage ;;
        \?) echo "mkbackup.sh: unknown option -$OPTARG" >&2; usage ;;
    esac
done
shift $(( OPTIND - 1 ))
(( $# > 0 )) || usage

status=0
for file in "$@"; do
    if [[ ! -f $file ]]; then
        echo "mkbackup.sh: $file: no such file" >&2
        status=1
        continue
    fi
    cp -- "$file" "$file$suffix"
    if (( verbose )); then
        echo "$file -> $file$suffix"
    fi
done
exit "$status"
SCRIPT
chmod +x "$f"
