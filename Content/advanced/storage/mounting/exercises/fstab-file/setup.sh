set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace mounting
ws=$LEARNER_HOME/lessons/mounting
install -d -o learner -g learner "$ws/library" "$ws/cache" "$ws/mirror"
if [ ! -f "$ws/library/catalogue.txt" ]; then
    printf 'Dune\nThe Hobbit\nNeuromancer\n' > "$ws/library/catalogue.txt"
    chown learner:learner "$ws/library/catalogue.txt"
fi
