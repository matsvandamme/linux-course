set -euo pipefail
printf '# At least 12 characters, at least one digit.\nminlen = 12\ndcredit = -1\n' \
    | sudo tee /etc/security/pwquality.conf.d/50-local.conf >/dev/null
