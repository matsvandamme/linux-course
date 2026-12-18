set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace pipes
ws=$LEARNER_HOME/lessons/pipes

# visits.txt: fixed data for the lesson's demos (distinct counts, so no ties).
cat > "$ws/visits.txt" <<'DATA'
bob /index.html
dave /blog.html
bob /about.html
alice /index.html
bob /index.html
carol /contact.html
dave /index.html
bob /blog.html
alice /blog.html
dave /index.html
bob /about.html
DATA
chown learner:learner "$ws/visits.txt"

# access.log: a web server log with random, distinct request counts per address.
# Keep an existing log so the checks stay stable (setup must be idempotent).
log=$ws/access.log
if [ ! -s "$log" ]; then
    mapfile -t ips < <(printf '%s\n' 192.0.2.10 192.0.2.77 198.51.100.4 198.51.100.23 203.0.113.9 203.0.113.250 | shuf)
    mapfile -t counts < <(shuf -i 2-30 -n ${#ips[@]})
    paths=(/ /index.html /about.html /blog/ /contact.html /favicon.ico)
    tmp=$(mktemp)
    for i in "${!ips[@]}"; do
        for (( n = 0; n < counts[i]; n++ )); do
            printf '%s - - [18/Dec/2026:10:%02d:%02d +0000] "GET %s HTTP/1.1" 200 %d\n' \
                "${ips[i]}" $(( RANDOM % 60 )) $(( RANDOM % 60 )) "${paths[RANDOM % ${#paths[@]}]}" $(( RANDOM % 9000 + 200 ))
        done
    done > "$tmp"
    shuf "$tmp" > "$log"
    rm -f "$tmp"
    chown learner:learner "$log"
fi
