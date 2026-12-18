set -euo pipefail
# Remove the learner's intranet.course.test entries from /etc/hosts. Docker bind-mounts the
# file, so it's rewritten in place (a rename, as sed -i does, fails with "resource busy").
if grep -w 'intranet\.course\.test' /etc/hosts > /dev/null; then
    kept=$(awk '{ for (i = 1; i <= NF; i++) if (tolower($i) == "intranet.course.test") next; print }' /etc/hosts)
    printf '%s\n' "$kept" > /etc/hosts
fi
