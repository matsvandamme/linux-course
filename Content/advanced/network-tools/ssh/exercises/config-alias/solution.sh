set -euo pipefail
ssh_dir=/home/learner/.ssh
install -d -m 700 "$ssh_dir"
cat >> "$ssh_dir/config" <<'CONF'

Host coursepeer
    HostName peer
    User learner
    IdentityFile ~/.ssh/id_ed25519
CONF
chmod 600 "$ssh_dir/config"
# The alias needs a key that peer accepts (the key-login exercise); set one up if it's missing.
if ! ssh -o BatchMode=yes -o ConnectTimeout=10 coursepeer true </dev/null 2>/dev/null; then
    [ -f "$ssh_dir/id_ed25519" ] || ssh-keygen -q -t ed25519 -N '' -C 'learner@linuxcourse' -f "$ssh_dir/id_ed25519"
    askpass=$(mktemp)
    trap 'rm -f "$askpass"' EXIT
    printf '#!/bin/sh\necho learner\n' > "$askpass"
    chmod 700 "$askpass"
    SSH_ASKPASS=$askpass SSH_ASKPASS_REQUIRE=force \
        ssh-copy-id -i "$ssh_dir/id_ed25519.pub" -o StrictHostKeyChecking=accept-new peer </dev/null >/dev/null 2>&1
fi
ssh -o BatchMode=yes -o ConnectTimeout=10 coursepeer true </dev/null
