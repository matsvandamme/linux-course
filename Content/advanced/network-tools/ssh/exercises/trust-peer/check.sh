set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
kh=$LEARNER_HOME/.ssh/known_hosts

[ -f "$kh" ] || fail "There's no ~/.ssh/known_hosts yet. Connect with ssh peer and answer the host key question."
# Keys recorded for the name "peer" (hashed or not), as "type base64".
recorded=$(runuser -u "$LEARNER" -- ssh-keygen -F peer -f "$kh" 2>/dev/null | awk '!/^#/ && NF >= 3 { print $2, $3 }')
if [ -z "$recorded" ]; then
    fail "known_hosts has no key for the name peer. Connect with ssh peer (not its IP address) and answer yes."
fi
# The peer runs the same image, so its real host keys are this container's own.
real=$(cat /etc/ssh/ssh_host_*_key.pub 2>/dev/null | awk '{ print $1, $2 }')
while read -r line; do
    if printf '%s\n' "$real" | grep -qxF -- "$line"; then
        pass "peer's host key is in known_hosts. From now on, ssh checks it on every connection and warns loudly if it ever changes."
    fi
done <<< "$recorded"
fail "known_hosts holds a key for peer, but it isn't the peer's real key. Remove it with ssh-keygen -R peer and connect again."
