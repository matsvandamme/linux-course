set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/file-transfer

# Runs a command on the peer as learner. It logs in with the lab password, so it works
# whatever state the learner's own keys are in. The peer runs the same image, so its host key
# is this container's own.
peer_run() {
    local askpass known rc
    askpass=$(mktemp); known=$(mktemp)
    printf '#!/bin/sh\necho learner\n' > "$askpass"
    chmod 700 "$askpass"
    printf 'peer %s\n' "$(cut -d' ' -f1,2 /etc/ssh/ssh_host_ed25519_key.pub)" > "$known"
    SSH_ASKPASS=$askpass SSH_ASKPASS_REQUIRE=force timeout 30 ssh -F /dev/null \
        -o UserKnownHostsFile="$known" -o GlobalKnownHostsFile=/dev/null -o StrictHostKeyChecking=yes \
        -o PubkeyAuthentication=no -o NumberOfPasswordPrompts=1 -o ConnectTimeout=10 \
        -l learner peer "$@" </dev/null 2>/dev/null
    rc=$?
    rm -f "$askpass" "$known"
    return $rc
}

[ -f "$ws/payload.bin" ] || fail "payload.bin is missing from ~/lessons/file-transfer. Use Reset Lesson to get a new one."
want=$(sha256sum < "$ws/payload.bin" | cut -d' ' -f1)
remote=$(peer_run 'sha256sum < payload.bin 2>/dev/null' | cut -d' ' -f1)
if [ -z "$remote" ]; then
    if peer_run true; then
        fail "There's no payload.bin in your home directory on peer yet. Send it with scp payload.bin peer:"
    fi
    fail "The check couldn't log in to peer to look. Is the lab running? Try ping peer."
fi
[ "$remote" = "$want" ] || fail "peer has a payload.bin, but it isn't this one: its checksum differs. Copy ~/lessons/file-transfer/payload.bin again."
[ -f "$ws/returned.bin" ] || fail "payload.bin arrived on peer. Now copy it back as ~/lessons/file-transfer/returned.bin."
got=$(sha256sum < "$ws/returned.bin" | cut -d' ' -f1)
[ "$got" = "$want" ] || fail "returned.bin doesn't match payload.bin (different SHA-256). Copy peer's payload.bin back again."
pass "There and back again: three identical SHA-256 checksums (here, on peer and back here)."
