set -euo pipefail
# Undo everything this lesson's exercises install, so Reset Lesson starts from a clean system.
# apt-get (not apt) because scripts need its stable interface; purge also deletes conffiles.
pkgs=(cowsay libtext-charwidth-perl fortune-mod fortunes-min librecode0 figlet)
apt-mark unhold "${pkgs[@]}" >/dev/null 2>&1 || true
DEBIAN_FRONTEND=noninteractive apt-get purge -y -q "${pkgs[@]}" >/dev/null 2>&1
