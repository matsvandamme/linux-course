set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace robust-scripts
demo=$LEARNER_HOME/lessons/robust-scripts/demo

# Example scripts the lesson's transcripts use. Created once; the learner may change them.
if [ ! -d "$demo" ]; then
    install -d -o learner -g learner "$demo"

    cat > "$demo/opts.sh" <<'SCRIPT'
#!/bin/bash
# opts.sh [-v] [-n NAME] [FILE...]: how getopts reads options.
verbose=0
name=world
while getopts ':vn:' opt; do
    case $opt in
        v) verbose=1 ;;
        n) name=$OPTARG ;;
        :) echo "opts.sh: option -$OPTARG needs a value" >&2; exit 2 ;;
        \?) echo "opts.sh: unknown option -$OPTARG" >&2; exit 2 ;;
    esac
done
shift $(( OPTIND - 1 ))
echo "verbose=$verbose name=$name files=$*"
SCRIPT

    cat > "$demo/errexit.sh" <<'SCRIPT'
#!/bin/bash
# errexit.sh: where set -e does and doesn't stop a script.
set -e
check() {
    false
    echo "1. inside check, after false: still running"
}
if check; then echo "2. check was called by if, so set -e was off inside it"; fi
false || echo "3. false || ...: a failure on the left of || is allowed"
show() {
    local out=$(false)
    echo "4. local out=\$(false): the status of local hid the failure"
}
show
count=0
echo "5. about to run (( count++ )) with count=0"
(( count++ ))
echo "6. never printed"
SCRIPT

    cat > "$demo/nounset.sh" <<'SCRIPT'
#!/bin/bash
# nounset.sh: set -u catches a typo in a variable name.
set -u
name=Ada
echo "Hello, $nmae"
echo "never printed"
SCRIPT

    cat > "$demo/cleanup.sh" <<'SCRIPT'
#!/bin/bash
# cleanup.sh [fail|slow]: a temporary directory that is always removed.
set -euo pipefail
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"; echo "cleanup: removed the temporary directory" >&2' EXIT
echo "working in a temporary directory"
touch "$tmp/data"
case ${1-} in
    fail) false ;;
    slow) sleep 10 ;;
esac
echo "finished normally"
SCRIPT

    cat > "$demo/on-error.sh" <<'SCRIPT'
#!/bin/bash
# on-error.sh: report where a command failed.
set -eE
trap 'echo "error: line $LINENO exited with status $?" >&2' ERR
echo "step 1"
grep -q 'no such text' /etc/hostname
echo "step 2: never reached"
SCRIPT

    cat > "$demo/copy-notes.sh" <<'SCRIPT'
#!/bin/bash
# copy-notes.sh DIR: copy notes.txt into DIR.
backup_dir=$1
cp notes.txt $backup_dir
SCRIPT

    chmod 755 "$demo"/*.sh
    chown learner:learner "$demo"/*
fi
