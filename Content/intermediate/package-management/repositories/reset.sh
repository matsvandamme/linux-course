set -euo pipefail
# 1. Restore Ubuntu's own sources file from the copy drop-backports' setup made.
backup=/var/lib/linuxcourse/ubuntu.sources.orig
if [ -f "$backup" ]; then
    install -m 644 "$backup" /etc/apt/sources.list.d/ubuntu.sources
fi
# 2. Remove the course repository: its package, source entries, key, index files and the repo itself.
if dpkg-query -W pm-motd >/dev/null 2>&1; then
    dpkg --purge pm-motd >/dev/null 2>&1
fi
for f in /etc/apt/sources.list.d/*; do
    [ -f "$f" ] || continue
    [ "$f" = /etc/apt/sources.list.d/ubuntu.sources ] && continue
    if grep -q '/srv/pm-repo' "$f"; then rm -f "$f"; fi
done
rm -f /etc/apt/keyrings/pm-archive-keyring.gpg /var/lib/apt/lists/_srv_pm-repo_*
rm -rf /srv/pm-repo
