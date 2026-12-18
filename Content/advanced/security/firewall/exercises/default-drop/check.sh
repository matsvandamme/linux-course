set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
# Runs a command on the peer as learner (password learner) through SSH, without a terminal:
# SSH_ASKPASS_REQUIRE=force makes ssh ask the askpass helper for the password.
on_peer() {
    local helper rc
    helper=$(mktemp)
    printf '#!/bin/sh\necho learner\n' > "$helper"
    chmod 700 "$helper"
    SSH_ASKPASS=$helper SSH_ASKPASS_REQUIRE=force DISPLAY=none timeout 25 setsid -w \
        ssh -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR \
            -o ConnectTimeout=5 -o PreferredAuthentications=password -o NumberOfPasswordPrompts=1 \
            learner@peer "$1" </dev/null 2>/dev/null
    rc=$?
    rm -f "$helper"
    return $rc
}

if ! getent hosts peer >/dev/null; then
    if nft list table ip nat 2>/dev/null | grep DOCKER_OUTPUT >/dev/null; then
        fail "Name lookups for peer fail: your rules drop the DNS answers, which come back over lo. Accept iif lo and ct state established,related."
    fi
    fail "Docker's DNS rules (table ip nat) are gone, so the name peer no longer resolves. That's what flush ruleset does here; use Reset Lesson to restore them."
fi
json=$(nft -j list table inet sec_fw 2>/dev/null) || fail "There's no table inet sec_fw yet."
printf '%s' "$json" | jq -e '[.nftables[].chain? | select(. != null and .hook == "input" and .type == "filter")] | length > 0' >/dev/null \
    || fail "Table sec_fw has no base chain on the input hook (type filter hook input …)."
printf '%s' "$json" | jq -e '[.nftables[].chain? | select(. != null and .hook == "input" and .policy == "drop")] | length > 0' >/dev/null \
    || fail "Your input chain's policy is still accept, so anything you don't block gets in. Make the policy drop."
[ -n "$(ss -Htln 'sport = :22')" ] || fail "Nothing listens on port 22 in your container. Start sshd with sudo /usr/sbin/sshd, or use Reset Lesson."
[ -n "$(ss -Htln 'sport = :8080')" ] || fail "The admin panel on port 8080 isn't running. Use Reset Lesson to start it again."
nc -z -w 4 peer 22 2>/dev/null || fail "Your own connections to peer now time out: the replies are dropped by your input chain. Accept ct state established,related."

me=$(hostname -i | awk '{ print $1 }')
result=$(on_peer "nc -z -w 3 $me 22 && echo open22; nc -z -w 3 $me 8080 && echo open8080; echo probed")
case $result in *probed*) ;; *) fail "The check couldn't log in to peer to test your firewall from outside. Is outgoing SSH to peer still allowed?" ;; esac
case $result in *open22*) ;; *) fail "Seen from peer, port 22 on your container is blocked. Allow tcp dport 22." ;; esac
case $result in *open8080*) fail "Seen from peer, the admin panel on port 8080 is still reachable." ;; esac
pass "From peer, SSH gets in and port 8080 doesn't, while your own connections still work thanks to connection tracking."
