set -euo pipefail
# Undo what this lesson's setups and exercises change: holds, installed packages, the question record.
pkgs=(sl cowsay libtext-charwidth-perl)
apt-mark unhold "${pkgs[@]}" >/dev/null 2>&1 || true
DEBIAN_FRONTEND=noninteractive apt-get purge -y -q "${pkgs[@]}" >/dev/null 2>&1
rm -f /var/lib/linuxcourse/dpkg-queries-file
