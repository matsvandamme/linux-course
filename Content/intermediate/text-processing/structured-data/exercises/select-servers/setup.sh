set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace structured-data
ws=$LEARNER_HOME/lessons/structured-data

# The exercise input: a JSON inventory of servers.
store=/var/lib/linuxcourse/text-processing
orig=$store/structured-inventory.json
install -d -m 700 "$store"
if [ ! -s "$orig" ]; then
    roles=(web web web db cache queue)
    envs=(prod prod staging dev)
    {
        echo '['
        n=12
        for i in $(seq 1 $n); do
            role=${roles[RANDOM % ${#roles[@]}]}
            env=${envs[RANDOM % ${#envs[@]}]}
            # Guarantee a few matches and a few near misses.
            case $i in 2|7) role=web; env=prod ;; 4) role=web; env=staging ;; 9) role=db; env=prod ;; esac
            sep=,; [ "$i" -eq "$n" ] && sep=
            printf '  {"name": "%s%02d", "role": "%s", "env": "%s", "cpus": %d, "ip": "10.%d.0.%d"}%s\n' \
                "$role" "$i" "$role" "$env" $(( 1 << (RANDOM % 4) )) $(( RANDOM % 4 )) $(( i + 10 )) "$sep"
        done
        echo ']'
    } > "$orig"
    chmod 600 "$orig"
fi
if [ ! -f "$ws/inventory.json" ]; then
    install -m 644 -o learner -g learner "$orig" "$ws/inventory.json"
fi
