set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace comparing-files
ws=$LEARNER_HOME/lessons/comparing-files

if [ ! -f "$ws/motd.orig" ]; then
    printf '%s\n' 'Welcome to web01' 'Maintenance window: Sundays 02:00-04:00' 'Contact: ops@example.com' \
        'Please log out when you are done.' > "$ws/motd.orig"
    printf '%s\n' 'Welcome to web01' 'Maintenance window: Saturdays 22:00-23:00' 'Contact: ops-team@example.com' \
        'Please log out when you are done.' 'Have a nice day!' > "$ws/motd"
    chown learner:learner "$ws/motd.orig" "$ws/motd"
fi
