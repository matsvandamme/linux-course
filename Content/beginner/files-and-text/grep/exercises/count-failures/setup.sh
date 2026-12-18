set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace grep
ws=$LEARNER_HOME/lessons/grep

# Fixed demo files for the lesson's verified transcripts.
if [ ! -f "$ws/app.log" ]; then
    cat > "$ws/app.log" <<'LOG'
2026-05-04 09:12:01 INFO  user alice logged in
2026-05-04 09:12:45 ERROR payment service unreachable
2026-05-04 09:13:02 INFO  user bob logged in
2026-05-04 09:15:30 WARN  disk usage at 91%
2026-05-04 09:16:11 error retrying payment service
2026-05-04 09:17:00 INFO  payment service reachable again
2026-05-04 09:20:41 INFO  user alice logged out
LOG
fi
if [ ! -f "$ws/server.conf" ]; then
    cat > "$ws/server.conf" <<'CONF'
# Example server settings
Port 22
#Port 2222

PermitRootLogin no
# PasswordAuthentication yes
PasswordAuthentication no
X11Forwarding no
CONF
fi
if [ ! -f "$ws/ports.txt" ]; then
    printf '%s\n' 'port 8080 is open' 'the airport shuttle leaves at nine' \
        'ports 80 and 443 are open' 'report port 22 to the admin' > "$ws/ports.txt"
fi
if [ ! -d "$ws/project" ]; then
    mkdir -p "$ws/project/src" "$ws/project/docs"
    printf '%s\n' 'def main():' '    # TODO: read the config file' '    print("hello")' > "$ws/project/src/main.py"
    printf '%s\n' 'def helper():' '    return 42' > "$ws/project/src/helper.py"
    printf '%s\n' '# Project notes' 'Nothing to do here yet.' > "$ws/project/docs/README.md"
fi

# The exercise: a week of SSH logins with a random number of failures.
if [ ! -f "$ws/auth.log" ]; then
    users=(alice bob carol dave admin root oracle test)
    ips=(203.0.113.7 198.51.100.23 192.0.2.44 203.0.113.99 198.51.100.4)
    for n in $(seq 1 400); do
        ts=$(printf 'May %2d %02d:%02d:%02d' $(( n / 60 + 4 )) $(( (n * 7) % 24 )) $(( (n * 13) % 60 )) $(( (n * 29) % 60 )))
        pid=$(( 1000 + n * 3 ))
        user=${users[RANDOM % 8]}
        ip=${ips[RANDOM % 5]}
        case $(( RANDOM % 10 )) in
            0|1|2) echo "$ts server sshd[$pid]: Failed password for $user from $ip port $(( 40000 + n )) ssh2" ;;
            3)     echo "$ts server sshd[$pid]: Failed password for invalid user $user from $ip port $(( 40000 + n )) ssh2" ;;
            4)     echo "$ts server sshd[$pid]: pam_unix(sshd:auth): authentication failure; user=$user" ;;
            5|6)   echo "$ts server sshd[$pid]: Accepted password for $user from $ip port $(( 40000 + n )) ssh2" ;;
            *)     echo "$ts server sshd[$pid]: Connection closed by $ip port $(( 40000 + n ))" ;;
        esac
    done > "$ws/auth.log"
fi
chown -R learner:learner "$ws"
