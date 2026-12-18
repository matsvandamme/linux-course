set -euo pipefail
cd /home/learner/lessons/structured-data
sort customers.csv > customers.sorted
sort orders.csv > orders.sorted
join -t, customers.sorted orders.sorted > joined.csv
