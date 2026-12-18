set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace reading-files
ws=$LEARNER_HOME/lessons/reading-files

# A long staff handbook with two door codes in it; only the server room's counts.
if [ ! -f "$ws/handbook.txt" ]; then
    sentences=(
        "Staff are expected to keep their desks tidy at the end of each day."
        "Holiday requests must be submitted at least two weeks in advance."
        "The coffee machine on the second floor is cleaned every Friday."
        "Visitors sign in at reception and wear a badge at all times."
        "Expense claims are paid on the last working day of the month."
        "Report broken equipment to the facilities team as soon as possible."
        "Meeting rooms can be booked through the shared calendar."
        "Fire drills take place twice a year without prior warning."
        "Laptops must be locked when you leave your desk."
        "The car park closes at nine in the evening."
    )
    bike=$(shuf -i 1000-9999 -n 1)
    server=$(shuf -i 1000-9999 -n 1)
    while [ "$server" = "$bike" ]; do server=$(shuf -i 1000-9999 -n 1); done
    bike_at=$(shuf -i 150-450 -n 1)
    server_at=$(shuf -i 600-1100 -n 1)
    for n in $(seq 1 1200); do
        if [ "$n" -eq 1 ]; then
            echo "STAFF HANDBOOK"
        elif [ "$n" -eq "$bike_at" ]; then
            echo "The door code for the bike shed is $bike."
        elif [ "$n" -eq "$server_at" ]; then
            echo "The door code for the server room is $server. Never write it down."
        elif [ $(( n % 40 )) -eq 2 ]; then
            echo
            echo "Section $(( n / 40 + 1 ))"
        else
            echo "${sentences[RANDOM % ${#sentences[@]}]}"
        fi
    done > "$ws/handbook.txt"
    chown learner:learner "$ws/handbook.txt"
fi
