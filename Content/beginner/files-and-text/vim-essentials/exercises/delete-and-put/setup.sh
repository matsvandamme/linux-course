set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace vim-essentials
ws=$LEARNER_HOME/lessons/vim-essentials

if [ ! -f "$ws/playlist.txt" ]; then
    printf '%s\n' \
        '2. Rainy Harbour' \
        'ADVERT: Buy one, get one free!' \
        '3. Neon Streets' \
        'ADVERT: Buy one, get one free!' \
        '4. Slow Train Home' \
        '5. Last Light' \
        '1. Morning Coffee' > "$ws/playlist.txt"
    chown learner:learner "$ws/playlist.txt"
fi
