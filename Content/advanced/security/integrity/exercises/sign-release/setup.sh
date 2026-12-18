set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace integrity
ws=$LEARNER_HOME/lessons/integrity
install -d -m 700 -o learner -g learner "$ws/gnupg"
if [ ! -f "$ws/announce.txt" ]; then
    printf 'Release 2.4 is out.\nSHA-256 of release.tar.gz: see SHA256SUMS.\n' > "$ws/announce.txt"
    chown learner:learner "$ws/announce.txt"
fi
