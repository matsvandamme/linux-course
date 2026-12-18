set -euo pipefail
p=/etc/apparmor.d/usr.local.bin.sec-report
sudo sed -i -e 's|^\(  /etc/hostname r\)$|\1,|' \
            -e 's|^profile sec-report /usr/local/bin/sec-report {|profile sec-report /usr/local/bin/sec-report flags=(complain) {|' "$p"
apparmor_parser -Q -K "$p" 2>/dev/null
