set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace text-tools
ws=$LEARNER_HOME/lessons/text-tools

# Fixed demo files for the lesson's verified transcripts.
if [ ! -f "$ws/staff.csv" ]; then
    printf '%s\n' 'Femi,Finance,45,Lagos' 'Ben,IT,28,Leeds' 'Ana,Sales,34,Lisbon' 'Dmitri,Finance,37,Riga' \
        'Emma,Sales,25,Ghent' 'Chloe,IT,41,Paris' > "$ws/staff.csv"
fi
if [ ! -f "$ws/sizes.txt" ]; then
    printf '%s\n' 9 100 25 1000 3 > "$ws/sizes.txt"
fi
if [ ! -f "$ws/visitors.txt" ]; then
    printf '%s\n' Belgium France Belgium Spain France Belgium Japan Spain Belgium > "$ws/visitors.txt"
fi
if [ ! -f "$ws/poem.txt" ]; then
    printf '%s\n' 'The shell reads the line,' 'splits it into words,' 'and runs the first one.' > "$ws/poem.txt"
fi

# The exercise: quiz scores in random order, every score different.
if [ ! -f "$ws/scores.txt" ]; then
    names=(amira bruno chen dana eli fatima goran hana ivan jules kofi lena mateo nadia oscar)
    mapfile -t points < <(shuf -i 5-250 -n ${#names[@]})
    for i in "${!names[@]}"; do
        printf '%s:%s\n' "${names[$i]}" "${points[$i]}"
    done | shuf > "$ws/scores.txt"
fi
chown -R learner:learner "$ws"
