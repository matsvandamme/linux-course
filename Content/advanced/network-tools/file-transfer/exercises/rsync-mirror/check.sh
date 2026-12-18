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

[ -f "$ws/site/index.html" ] || fail "site/index.html is missing from ~/lessons/file-transfer. Use Reset Lesson to get the site back."
files=(index.html css/style.css blog/first-post.html blog/second-post.html)
want=$(cd "$ws/site" && sha256sum "${files[@]}" 2>/dev/null)
got=$(peer_run "cd public 2>/dev/null && sha256sum ${files[*]} 2>/dev/null")
[ "$got" = "$want" ] && pass "public on peer mirrors site: same files, same paths, same contents. Run the same rsync again and it sends almost nothing."
peer_run true || fail "The check couldn't log in to peer to look. Is the lab running? Try ping peer."
if peer_run 'test -e public/site/index.html'; then
    fail "peer has public/site/index.html: rsync copied the folder itself. Add a trailing slash to the source (site/) to copy its contents."
fi
peer_run 'test -d public' || fail "There's no public directory on peer yet."
peer_run 'test -e public/index.html' || fail "public exists on peer, but there's no index.html directly inside it."
fail "public on peer doesn't match site yet (a file is missing or out of date). Run rsync again."
