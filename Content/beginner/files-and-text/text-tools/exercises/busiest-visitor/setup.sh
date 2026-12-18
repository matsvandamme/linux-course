set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace text-tools
ws=$LEARNER_HOME/lessons/text-tools

# A web server access log. One address, chosen at random, makes clearly the most requests.
if [ ! -f "$ws/access.log" ]; then
    ips=(203.0.113.7 198.51.100.23 192.0.2.44 203.0.113.99 198.51.100.4 192.0.2.150 203.0.113.18 198.51.100.77)
    top=${ips[RANDOM % ${#ips[@]}]}
    pages=(/ /index.html /shop /shop/cart /about /contact /images/logo.png /style.css)
    {
        for n in $(seq 1 300); do
            if [ $(( RANDOM % 4 )) -eq 0 ]; then ip=$top; else ip=${ips[RANDOM % ${#ips[@]}]}; fi
            printf '%s - - [12/May/2026:%02d:%02d:%02d +0000] "GET %s HTTP/1.1" %s %d\n' \
                "$ip" $(( 8 + n / 30 )) $(( (n * 7) % 60 )) $(( (n * 13) % 60 )) \
                "${pages[RANDOM % ${#pages[@]}]}" "$( [ $(( RANDOM % 10 )) -eq 0 ] && echo 404 || echo 200 )" $(( RANDOM % 9000 + 200 ))
        done
    } > "$ws/access.log"
    chown learner:learner "$ws/access.log"
fi
