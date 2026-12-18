set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace compression
ws=$LEARNER_HOME/lessons/compression

install -d -o learner -g learner "$ws/inbox"
if [ ! -f "$ws/inbox/delivery" ]; then
    tmp=$(mktemp -d)
    mkdir -p "$tmp/figures"
    printf 'Quarterly report: sales are up.\n' > "$tmp/report.txt"
    printf 'month,sales\njan,10\nfeb,12\nmar,15\n' > "$tmp/figures/q1.csv"
    printf 'month,sales\napr,14\nmay,18\njun,21\n' > "$tmp/figures/q2.csv"
    (cd "$tmp" && zip -qr delivery.zip report.txt figures)
    mv "$tmp/delivery.zip" "$ws/inbox/delivery"
    rm -rf -- "$tmp"
    chown learner:learner "$ws/inbox/delivery"
fi
