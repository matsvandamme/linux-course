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

[ -f "$ws/report.txt" ] || fail "report.txt is missing from ~/lessons/file-transfer. Use Reset Lesson to get a new one."
[ -f "$ws/upload.sftp" ] || fail "There's no batch file ~/lessons/file-transfer/upload.sftp yet."
grep -Eq '^[[:space:]]*[-@]*put[[:space:]]' "$ws/upload.sftp" || fail "upload.sftp has no put command, so it doesn't upload anything."
want=$(sha256sum < "$ws/report.txt" | cut -d' ' -f1)
remote=$(peer_run 'sha256sum < reports/report.txt 2>/dev/null' | cut -d' ' -f1)
if [ -z "$remote" ]; then
    peer_run true || fail "The check couldn't log in to peer to look. Is the lab running? Try ping peer."
    if peer_run 'test -d reports'; then
        fail "reports exists on peer, but report.txt isn't in it. Run your batch file with sftp -b upload.sftp peer."
    fi
    fail "There's no reports directory on peer yet. Run your batch file with sftp -b upload.sftp peer."
fi
[ "$remote" = "$want" ] || fail "peer has a reports/report.txt, but it's an older one. Run the batch file again."
grep -Eq '^[[:space:]]*-[[:space:]]*mkdir' "$ws/upload.sftp" \
    && pass "Uploaded, and because of the - before mkdir, your batch file can run again and again."
pass "Uploaded. Tip: write -mkdir so that the batch file doesn't stop when reports already exists."
