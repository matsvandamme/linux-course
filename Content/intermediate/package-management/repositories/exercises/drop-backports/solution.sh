set -euo pipefail
sudo sed -i 's/^Suites: noble noble-updates noble-backports$/Suites: noble noble-updates/' /etc/apt/sources.list.d/ubuntu.sources
