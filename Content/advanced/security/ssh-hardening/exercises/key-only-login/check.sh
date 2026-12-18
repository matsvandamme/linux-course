set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/ssh-hardening
key=$ws/sec-ops_key
opts=(-o BatchMode=yes -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR -o ConnectTimeout=5)

[ -f "$key" ] || fail "There's no private key at ~/lessons/ssh-hardening/sec-ops_key yet. Create the pair with ssh-keygen -f."
[ -n "$(ss -Htln 'sport = :22' 2>/dev/null)" ] || fail "Nothing listens on port 22. Start the server with sudo /usr/sbin/sshd (after sudo mkdir -p /run/sshd)."
who=$(runuser -u learner -- ssh "${opts[@]}" -i "$key" -o IdentitiesOnly=yes sec-ops@localhost 'id -un' 2>/dev/null </dev/null)
if [ "$who" != sec-ops ]; then
    ak=/home/sec-ops/.ssh/authorized_keys
    [ -f "$ak" ] || fail "The key doesn't get you in: /home/sec-ops/.ssh/authorized_keys doesn't exist."
    [ "$(stat -c %U "$ak")" = sec-ops ] || fail "The key doesn't get you in: authorized_keys belongs to $(stat -c %U "$ak"), and sshd's StrictModes wants sec-ops to own it."
    for p in /home/sec-ops /home/sec-ops/.ssh "$ak"; do
        m=$(( 8#$(stat -c %a "$p") ))
        (( m & 8#022 )) && fail "The key doesn't get you in: $p is writable by group or others, so sshd ignores the key (StrictModes)."
    done
    grep -qF "$(awk '{print $2}' "$key.pub" 2>/dev/null)" "$ak" 2>/dev/null || fail "The key doesn't get you in: authorized_keys doesn't contain sec-ops_key.pub."
    fail "The key doesn't get you in as sec-ops. Try ssh -v -i ~/lessons/ssh-hardening/sec-ops_key sec-ops@localhost to see why."
fi
methods=$(runuser -u learner -- ssh "${opts[@]}" -o PubkeyAuthentication=no sec-ops@localhost true 2>&1 </dev/null)
case $methods in
    *password*|*keyboard-interactive*)
        fail "Your key works, but the running sshd still offers password logins. Finish the previous exercise, then reload sshd with sudo kill -HUP \$(cat /run/sshd.pid)." ;;
esac
pass "sec-ops logs in with a key, and the server now answers \"Permission denied (publickey)\" to anyone without one."
