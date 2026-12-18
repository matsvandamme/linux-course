set -euo pipefail
sudo groupadd devs
sudo usermod -aG devs alice
sudo gpasswd -a bob devs
