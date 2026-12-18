set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
saved=/var/lib/linuxcourse/security-ssh-hardening-sshd_config
install -d -m 755 /run/sshd

if [ -f "$saved" ] && ! cmp -s "$saved" /etc/ssh/sshd_config; then
    fail "/etc/ssh/sshd_config itself was changed. Leave it as shipped and put your settings in a file in /etc/ssh/sshd_config.d/."
fi
if ! errors=$(sshd -t 2>&1); then
    fail "sshd -t rejects the configuration: $(printf '%s\n' "$errors" | head -n 1)"
fi
eff=$(sshd -T 2>/dev/null)
value() { printf '%s\n' "$eff" | awk -v k="$1" '$1 == k { print $2; exit }'; }

if [ "$(value passwordauthentication)" != no ]; then
    later=$(grep -lis '^[[:space:]]*PasswordAuthentication[[:space:]]\+no' /etc/ssh/sshd_config.d/*.conf 2>/dev/null | head -n 1)
    if [ -n "$later" ]; then
        fail "$later says PasswordAuthentication no, but sshd -T still shows yes: another file is read first and sshd keeps the first value."
    fi
    fail "sshd -T still shows passwordauthentication yes."
fi
[ "$(value permitrootlogin)" = no ] || fail "sshd -T shows permitrootlogin $(value permitrootlogin); it should be no."
[ "$(value maxauthtries)" = 3 ] || fail "sshd -T shows maxauthtries $(value maxauthtries); it should be 3."
pass "The effective configuration has no root logins, no passwords and 3 tries per connection. sshd -T is the source of truth."
