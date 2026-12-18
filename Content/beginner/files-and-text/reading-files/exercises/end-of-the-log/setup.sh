set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace reading-files
ws=$LEARNER_HOME/lessons/reading-files

# A week of nightly backup runs. Each run ends with its own verification code;
# only the last line of the file belongs to the latest run.
if [ ! -f "$ws/backup.log" ]; then
    dirs=(/etc /home /var/www /srv/data /opt/app)
    for day in 01 02 03 04 05 06 07; do
        printf '2026-04-%s 02:00:00 backup run started\n' "$day"
        for n in $(seq 1 60); do
            printf '2026-04-%s 02:%02d:%02d copied %s/file-%03d (%d KB)\n' \
                "$day" $(( n / 4 )) $(( (n * 7) % 60 )) "${dirs[RANDOM % 5]}" "$n" $(( RANDOM % 900 + 10 ))
        done
        code=$(tr -dc 'A-HJ-NP-Z2-9' < /dev/urandom | head -c 6 || true)
        printf '2026-04-%s 02:16:00 backup finished, verification code %s\n' "$day" "$code"
    done > "$ws/backup.log"
    chown learner:learner "$ws/backup.log"
fi
