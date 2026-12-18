set -euo pipefail
out=/home/learner/lessons/troubleshooting/open-ports.txt
: > "$out"
for port in 21 22 25 53 80 443 8080; do
    if nc -z -w 3 peer "$port" 2>/dev/null; then
        echo "$port" >> "$out"
    fi
done
