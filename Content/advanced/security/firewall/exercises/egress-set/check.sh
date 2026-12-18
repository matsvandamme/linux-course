set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh

if ! getent hosts peer >/dev/null; then
    if nft list table ip nat 2>/dev/null | grep DOCKER_OUTPUT >/dev/null; then
        fail "Name lookups for peer fail: your rules drop the DNS answers, which come back over lo. Accept iif lo and ct state established,related."
    fi
    fail "Docker's DNS rules (table ip nat) are gone, so the name peer no longer resolves. That's what flush ruleset does here; use Reset Lesson to restore them."
fi
json=$(nft -j list table inet sec_fw 2>/dev/null) || fail "There's no table inet sec_fw yet."
set_json=$(printf '%s' "$json" | jq -c '.nftables[].set? | select(. != null and .name == "web_ports")')
[ -n "$set_json" ] || fail "Table sec_fw has no set called web_ports."
printf '%s' "$set_json" | jq -e '.type == "inet_service"' >/dev/null || fail "web_ports should hold ports: its type must be inet_service."
printf '%s' "$set_json" | jq -e '(.elem // []) as $e | ($e | index(80)) != null and ($e | index(443)) != null' >/dev/null \
    || fail "web_ports should contain 80 and 443. List it with sudo nft list set inet sec_fw web_ports."
out=$(printf '%s' "$json" | jq -r '.nftables[].chain? | select(. != null and .hook == "output") | .name' | head -n 1)
[ -n "$out" ] || fail "Table sec_fw has no base chain on the output hook yet."
rule=$(printf '%s' "$json" | jq -c --arg c "$out" '.nftables[].rule? | select(. != null and .chain == $c) | select(any(.expr[]; .match?.right == "@web_ports"))' | head -n 1)
[ -n "$rule" ] || fail "No rule in the $out chain uses @web_ports yet."
printf '%s' "$rule" | jq -e 'any(.expr[]; has("reject") or has("drop"))' >/dev/null || fail "Your @web_ports rule doesn't reject or drop anything."
printf '%s' "$rule" | jq -e 'any(.expr[]; has("counter"))' >/dev/null || fail "Add a counter to the @web_ports rule, so you can see it working."

nc -z -w 4 peer 22 2>/dev/null || fail "SSH to peer doesn't work any more. Only ports 80 and 443 should be blocked."
code=$(curl -s -m 4 -o /dev/null -w '%{http_code}' http://peer/ 2>/dev/null)
[ "$code" = 200 ] && fail "curl http://peer/ still gets through. Is the rule in a chain hooked to output?"
packets=$(nft -j list table inet sec_fw | jq --arg c "$out" '[.nftables[].rule? | select(. != null and .chain == $c) | select(any(.expr[]; .match?.right == "@web_ports")) | .expr[] | .counter?.packets // empty] | add // 0')
[ "${packets:-0}" -gt 0 ] || fail "The rule's counter is still 0, so the blocked request didn't hit it. Check the rule's order and match."
pass "Web traffic out is blocked and counted ($packets packets so far), while SSH still works."
