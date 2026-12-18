set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace auditing-logins
record=/var/lib/linuxcourse/security-auditing-breach
install -d -m 700 /var/lib/linuxcourse
if [ -f "$record" ] && getent passwd "$(cat "$record")" >/dev/null; then exit 0; fi

# Logging first: rsyslogd writes auth and authpriv messages to /var/log/auth.log.
pgrep -x rsyslogd >/dev/null || rsyslogd >/dev/null 2>&1
# A real SSH server, so the events below are genuine logins over the loopback interface.
install -d -m 755 /run/sshd
[ -n "$(ss -Htln 'sport = :22')" ] || /usr/sbin/sshd
for _ in $(seq 50); do
    if pgrep -x rsyslogd >/dev/null && [ -n "$(ss -Htln 'sport = :22')" ]; then break; fi
    sleep 0.1
done

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
declare -A pw
for u in sec-dana sec-eli sec-finn; do
    getent passwd "$u" >/dev/null || useradd -m -s /bin/bash "$u"
    pw[$u]=$(head -c 12 /dev/urandom | base64 | tr -dc 'A-Za-z0-9')
    printf '%s:%s\n' "$u" "${pw[$u]}" | chpasswd 2>/dev/null
    printf '#!/bin/sh\necho %s\n' "${pw[$u]}" > "$tmp/$u"
done
printf '#!/bin/sh\necho Summer2024!\n' > "$tmp/wrong"
chmod 700 "$tmp"/*

users=(sec-dana sec-eli sec-finn)
victim=${users[$(( RANDOM % 3 ))]}
regular=${users[$(( (RANDOM % 2 + 1 + $(printf '%s\n' "${users[@]}" | grep -nx "$victim" | cut -d: -f1) - 1) % 3 ))]}

# login SOURCE-IP USER ASKPASS [extra ssh options...]
login() {
    local src=$1 user=$2 pass=$3; shift 3
    SSH_ASKPASS=$pass SSH_ASKPASS_REQUIRE=force DISPLAY=none timeout 20 \
        ssh -4 -b "$src" -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=QUIET \
            -o PreferredAuthentications=password -o NumberOfPasswordPrompts=1 -o ConnectTimeout=5 \
            "$@" "$user@127.0.0.1" true </dev/null >/dev/null 2>&1 || true
}
# An ordinary morning login.
login 127.0.0.1 "$regular" "$tmp/$regular" -tt
sleep 1
# A password-guessing run from one address: unknown names first, then real accounts.
for u in admin oracle test; do login 127.0.0.66 "$u" "$tmp/wrong" & done
wait
for u in sec-dana sec-eli sec-finn "$victim" "$victim"; do login 127.0.0.66 "$u" "$tmp/wrong" & done
wait
sleep 1
# ...and one guess that worked.
login 127.0.0.66 "$victim" "$tmp/$victim" -tt
sleep 0.5
printf '%s\n' "$victim" > "$record"
chmod 600 "$record"
