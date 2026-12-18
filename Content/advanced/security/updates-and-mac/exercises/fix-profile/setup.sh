set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace updates-and-mac
if [ ! -f /usr/local/bin/sec-report ]; then
    cat > /usr/local/bin/sec-report <<'SCRIPT'
#!/usr/bin/bash
# Appends a one-line status report to /var/log/sec-report.log.
printf '%s %s up\n' "$(date -u +%FT%TZ)" "$(cat /etc/hostname)" >> /var/log/sec-report.log
SCRIPT
    chmod 755 /usr/local/bin/sec-report
fi
if [ ! -f /etc/apparmor.d/usr.local.bin.sec-report ]; then
    cat > /etc/apparmor.d/usr.local.bin.sec-report <<'PROFILE'
# AppArmor profile for /usr/local/bin/sec-report (draft: doesn't load yet).
abi <abi/4.0>,
include <tunables/global>

profile sec-report /usr/local/bin/sec-report {
  include <abstractions/base>

  /usr/local/bin/sec-report r,
  /usr/bin/bash ix,
  /usr/bin/date ix,
  /usr/bin/cat ix,

  /etc/hostname r
  /var/log/sec-report.log w,

  deny /etc/shadow r,
}
PROFILE
    chmod 644 /etc/apparmor.d/usr.local.bin.sec-report
fi
