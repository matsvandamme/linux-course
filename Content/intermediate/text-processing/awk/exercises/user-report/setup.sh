set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace awk
ws=$LEARNER_HOME/lessons/awk

# The exercise input: a CSV with a header line, then date,user,file,bytes.
store=/var/lib/linuxcourse/text-processing
orig=$store/awk-uploads.csv
install -d -m 700 "$store"
if [ ! -s "$orig" ]; then
    mapfile -t users < <(printf '%s\n' farah gustav hiro ines jonas kemal | shuf -n $(( RANDOM % 3 + 3 )))
    {
        echo 'date,user,file,bytes'
        for i in $(seq 1 22); do
            printf '2026-12-%02d,%s,file%02d.dat,%d\n' $(( i / 2 + 1 )) \
                "${users[RANDOM % ${#users[@]}]}" "$i" $(( RANDOM * 7 % 250000 + 500 ))
        done
    } > "$orig"
    chmod 600 "$orig"
fi
if [ ! -f "$ws/uploads.csv" ]; then
    install -m 644 -o learner -g learner "$orig" "$ws/uploads.csv"
fi
