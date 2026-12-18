set -euo pipefail
# Which files did sec-gus make setuid with sudo?
for f in $(sudo awk '/sudo: +sec-gus :/ && /COMMAND=\/usr\/bin\/chmod 4755/ { print $NF }' /var/log/auth.log); do
    sudo rm -f -- "$f"
done
sudo rm -f /etc/sudoers.d/sec-gus
