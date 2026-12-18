set -euo pipefail
# Keep the file, drop sec-intern's rule and its comment, and check the syntax before trusting it.
sudo sed -i -e '/sec-intern/d' -e '/database migration/d' /etc/sudoers.d/sec-team
sudo visudo -cf /etc/sudoers.d/sec-team >/dev/null
