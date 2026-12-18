set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/ssh-hardening
key=$ws/sec-guest_key
install -d -m 755 /run/sshd
opts=(-o BatchMode=yes -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR -o ConnectTimeout=5)

[ -f "$key" ] || fail "sec-guest's key is missing from ~/lessons/ssh-hardening. Use Reset Lesson to recreate it."
if ! errors=$(sshd -t 2>&1); then
    fail "sshd -t rejects the configuration: $(printf '%s\n' "$errors" | head -n 1)"
fi
allowed=$(sshd -T 2>/dev/null | awk '$1 == "allowusers" { print $2 }')
[ -n "$allowed" ] || fail "sshd -T shows no allowusers line yet, so every account may log in."
printf '%s\n' "$allowed" | grep -qx 'sec-ops' || fail "AllowUsers doesn't include sec-ops, who still needs to log in."
printf '%s\n' "$allowed" | grep -q 'sec-guest\|^\*' && fail "AllowUsers still lets sec-guest in."
[ -n "$(ss -Htln 'sport = :22' 2>/dev/null)" ] || fail "The configuration is right, but sshd isn't running. Start it with sudo /usr/sbin/sshd."
out=$(runuser -u learner -- ssh "${opts[@]}" -i "$key" -o IdentitiesOnly=yes sec-guest@localhost 'id -un' 2>&1 </dev/null)
if [ "$out" = sec-guest ]; then
    fail "The file says AllowUsers sec-ops, but the running sshd still lets sec-guest in. It reads its configuration only at start or on SIGHUP."
fi
pass "Only sec-ops may log in now, and the running server knows it. sec-guest's key is refused even though it's still in authorized_keys."
