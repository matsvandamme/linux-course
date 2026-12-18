set -euo pipefail
# What dpkg-reconfigure unattended-upgrades would write:
printf 'APT::Periodic::Update-Package-Lists "1";\nAPT::Periodic::Unattended-Upgrade "1";\n' \
    | sudo tee /etc/apt/apt.conf.d/20auto-upgrades >/dev/null
# This Docker image switches periodic APT jobs off in a file that is read later; remove it.
sudo rm -f /etc/apt/apt.conf.d/docker-disable-periodic-update
