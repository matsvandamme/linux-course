set -euo pipefail
sudo install -m 644 /srv/pm-repo/pm-archive-keyring.gpg /etc/apt/keyrings/pm-archive-keyring.gpg
sudo tee /etc/apt/sources.list.d/pm-repo.sources >/dev/null <<'SOURCES'
Types: deb
URIs: file:/srv/pm-repo
Suites: ./
Signed-By: /etc/apt/keyrings/pm-archive-keyring.gpg
SOURCES
# Refresh only this source, so the solution works with or without internet access.
sudo apt-get update -q -o Dir::Etc::SourceList=sources.list.d/pm-repo.sources \
    -o Dir::Etc::SourceParts=- -o APT::Get::List-Cleanup=0 >/dev/null 2>&1
sudo DEBIAN_FRONTEND=noninteractive apt-get install -y -q pm-motd >/dev/null 2>&1
