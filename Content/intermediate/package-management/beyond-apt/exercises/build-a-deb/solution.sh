set -euo pipefail
cd /home/learner/lessons/beyond-apt
mkdir -p pm-greet/DEBIAN
cat > pm-greet/DEBIAN/control <<'CONTROL'
Package: pm-greet
Version: 1.0
Architecture: all
Maintainer: Learner <learner@example.com>
Description: greets the user
 A tiny example package built with dpkg-deb.
CONTROL
dpkg-deb --root-owner-group --build pm-greet >/dev/null
sudo DEBIAN_FRONTEND=noninteractive apt-get install -y -q ./pm-greet.deb >/dev/null 2>&1
