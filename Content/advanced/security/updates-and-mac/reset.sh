set -euo pipefail
# APT: the Docker image's own setting that switches periodic APT jobs off...
printf 'APT::Periodic::Enable "0";\n' > /etc/apt/apt.conf.d/docker-disable-periodic-update.sec-new
if cmp -s /etc/apt/apt.conf.d/docker-disable-periodic-update.sec-new /etc/apt/apt.conf.d/docker-disable-periodic-update; then
    rm -f /etc/apt/apt.conf.d/docker-disable-periodic-update.sec-new
else
    chmod 644 /etc/apt/apt.conf.d/docker-disable-periodic-update.sec-new
    mv /etc/apt/apt.conf.d/docker-disable-periodic-update.sec-new /etc/apt/apt.conf.d/docker-disable-periodic-update
fi
# ...and any fragment added for automatic upgrades (a fresh container has none).
for f in /etc/apt/apt.conf.d/*; do
    case $(basename "$f") in
        01-vendor-ubuntu|01autoremove|70debconf|docker-*) continue ;;
    esac
    if grep -qs -e 'APT::Periodic' -e 'Unattended-Upgrade' "$f"; then rm -f -- "$f"; fi
done
if [ -f /etc/apt/apt.conf ] && grep -qs -e 'APT::Periodic' -e 'Unattended-Upgrade' /etc/apt/apt.conf; then rm -f /etc/apt/apt.conf; fi
# AppArmor practice profile and the program it confines.
rm -f /etc/apparmor.d/usr.local.bin.sec-report /etc/apparmor.d/sec-report /usr/local/bin/sec-report /var/log/sec-report.log
