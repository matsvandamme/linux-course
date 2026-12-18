set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace cgroups-intro
rec=/var/lib/linuxcourse/namespaces-and-cgroups
install -d -m 700 /var/lib/linuxcourse "$rec"
if [ ! -s "$rec/cgroups-intro-cpu-max" ]; then
    quotas=(12500 25000 37500 62500 75000 150000 250000)
    periods=(100000 50000 25000)
    printf '%s %s\n' "${quotas[$(( RANDOM % ${#quotas[@]} ))]}" "${periods[$(( RANDOM % ${#periods[@]} ))]}" > "$rec/cgroups-intro-cpu-max"
    chmod 600 "$rec/cgroups-intro-cpu-max"
fi
install -o learner -g learner -m 644 "$rec/cgroups-intro-cpu-max" "$WORKSPACE/sample-cpu-max.txt"
