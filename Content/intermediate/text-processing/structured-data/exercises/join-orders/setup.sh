set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace structured-data
ws=$LEARNER_HOME/lessons/structured-data

# Small fixed files for the lesson's examples.
printf '%s\n' 'bob,30,Ghent' 'alice,9,Antwerp' 'carol,100,Brussels' 'dave,30,Antwerp' > "$ws/staff.csv"
printf '%s\n' 'name,city,age' '"Smith, Anna",Ghent,34' 'Bob,Leuven,29' > "$ws/people.csv"
printf '%s\n' 'u03,carol' 'u01,alice' 'u02,bob' 'u04,dave' > "$ws/users.csv"
printf '%s\n' 'u02,laptop' 'u01,phone' 'u03,desk' 'u01,cable' 'u09,chair' > "$ws/purchases.csv"
printf '%s\n' alice bob carol erin > "$ws/monday.txt"
printf '%s\n' bob carol dave > "$ws/tuesday.txt"
cat > "$ws/hosts.json" <<'JSON'
[
  {"name": "web1", "role": "web", "cpus": 2, "tags": ["prod", "eu"], "ip": "10.0.0.11"},
  {"name": "web2", "role": "web", "cpus": 4, "tags": ["prod"], "ip": "10.0.0.12"},
  {"name": "db1", "role": "db", "cpus": 8, "tags": ["prod", "eu"], "ip": "10.0.0.21"},
  {"name": "test1", "role": "web", "cpus": 1, "tags": [], "ip": "10.0.9.5"}
]
JSON
chown learner:learner "$ws"/staff.csv "$ws"/people.csv "$ws"/users.csv "$ws"/purchases.csv \
    "$ws"/monday.txt "$ws"/tuesday.txt "$ws"/hosts.json

# The exercise input: customers and orders, both unsorted; some orders have no customer.
store=/var/lib/linuxcourse/text-processing
install -d -m 700 "$store"
if [ ! -s "$store/structured-customers.csv" ] || [ ! -s "$store/structured-orders.csv" ]; then
    names=(Ada Bram Chloe Daan Elif Femke Goran Hanna Ivo Jade Kobe Lina)
    items=(keyboard mouse monitor dock headset webcam cable charger stand lamp)
    ids=($(shuf -i 1-30 -n 8 | sort -n))
    for i in "${!ids[@]}"; do
        printf 'c%02d,%s\n' "${ids[i]}" "${names[i]}"
    done | shuf > "$store/structured-customers.csv"
    for _ in $(seq 1 14); do
        printf 'c%02d,%s\n' "${ids[RANDOM % ${#ids[@]}]}" "${items[RANDOM % ${#items[@]}]}"
    done > "$store/structured-orders.csv"
    printf 'c%02d,%s\n' 31 "${items[0]}" 33 "${items[1]}" >> "$store/structured-orders.csv"
    shuf -o "$store/structured-orders.csv" "$store/structured-orders.csv"
    chmod 600 "$store/structured-customers.csv" "$store/structured-orders.csv"
fi
for f in customers orders; do
    if [ ! -f "$ws/$f.csv" ]; then
        install -m 644 -o learner -g learner "$store/structured-$f.csv" "$ws/$f.csv"
    fi
done
