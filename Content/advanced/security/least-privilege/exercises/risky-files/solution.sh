set -euo pipefail
# Strip setuid/setgid from anything under /usr/local (no package ships files there).
sudo find /usr/local -xdev -type f -perm /6000 -exec chmod u-s,g-s {} +
# Shared directory: keep it writable for everyone, but add the sticky bit.
sudo chmod +t /srv/sec-dropbox
