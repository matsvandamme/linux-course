set -euo pipefail
# Audit what the root job runs: the script, what it sources, and every directory on the way.
script=$(awk '$1 !~ /^#/ && $6 == "root" { print $7 }' /etc/cron.d/si-rotate)
namei -l "$script" >/dev/null
sudo chown root:root /opt/si-jobs /opt/si-jobs/rotate.sh /opt/si-jobs/rotate.conf
sudo chmod go-w /opt/si-jobs /opt/si-jobs/rotate.sh /opt/si-jobs/rotate.conf
