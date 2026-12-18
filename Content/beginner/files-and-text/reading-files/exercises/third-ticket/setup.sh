set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace reading-files
ws=$LEARNER_HOME/lessons/reading-files

# Fixed demo files used by the lesson's verified transcripts.
if [ ! -f "$ws/server.log" ]; then
    cat > "$ws/server.log" <<'EOF'
2026-03-02 08:00:01 INFO  web01 service started
2026-03-02 08:00:02 INFO  web01 listening on port 8080
2026-03-02 08:03:15 INFO  web01 GET /index.html 200
2026-03-02 08:03:16 INFO  web01 GET /style.css 200
2026-03-02 08:04:40 WARN  web01 slow response from database (2.4 s)
2026-03-02 08:05:02 INFO  web01 GET /about.html 200
2026-03-02 08:07:19 ERROR web01 GET /admin 500 database timeout
2026-03-02 08:07:20 INFO  web01 retrying database connection
2026-03-02 08:07:22 INFO  web01 database connection restored
2026-03-02 08:09:51 INFO  web01 GET /index.html 200
2026-03-02 08:12:30 WARN  web01 disk usage at 85%
2026-03-02 08:15:00 INFO  web01 service stopping
EOF
fi
if [ ! -f "$ws/settings.conf" ]; then
    printf 'name = web01\nport\t= 8080   \nlog_level = info\n' > "$ws/settings.conf"
fi

# The exercise: a long queue of tickets in a random order.
if [ ! -f "$ws/tickets.txt" ]; then
    customers=(acme-corp blue-harbour city-library delta-foods evergreen-ltd fjord-travel)
    problems=("cannot log in" "invoice missing" "printer offline" "password reset" "slow website" "email bounced")
    for i in $(shuf -i 1000-9999 -n 300); do
        printf 'TCK-%s  %-13s %s\n' "$i" "${customers[RANDOM % 6]}" "${problems[RANDOM % 6]}"
    done > "$ws/tickets.txt"
fi
chown learner:learner "$ws"/*
