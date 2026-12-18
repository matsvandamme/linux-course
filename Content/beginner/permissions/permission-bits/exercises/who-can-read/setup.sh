set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace permission-bits

ws=$LEARNER_HOME/lessons/permission-bits
memos=$ws/memos
install -d -o learner -g learner "$memos" "$ws/readable"

# owner:group mode, chosen so that the first-matching class decides.
make_memo() {
    printf 'Memo %s: if you can read this, the kernel agreed.\n' "$1" > "$memos/$1"
    chown "$2" "$memos/$1"
    chmod "$3" "$memos/$1"
}
make_memo memo1.txt root:root 600
make_memo memo2.txt root:learner 640
make_memo memo3.txt root:root 644
make_memo memo4.txt learner:learner 044
make_memo memo5.txt root:learner 604
