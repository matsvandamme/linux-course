set -euo pipefail
# The account with failed passwords and then an accepted one from the same address.
attacker=$(sudo awk '/Failed password for sec-/ { for (i = 1; i <= NF; i++) if ($i == "from") print $(i + 1) }' /var/log/auth.log | sort | uniq -c | sort -rn | awk 'NR == 1 { print $2 }')
victim=$(sudo awk -v ip="$attacker" '/Accepted password for/ { for (i = 1; i <= NF; i++) if ($i == "from" && $(i + 1) == ip) print $(i - 1) }' /var/log/auth.log | tail -n 1)
[ -n "$victim" ]
sudo usermod -L -e 1 "$victim"
