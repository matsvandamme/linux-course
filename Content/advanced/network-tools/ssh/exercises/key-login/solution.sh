set -euo pipefail
ssh_dir=/home/learner/.ssh
install -d -m 700 "$ssh_dir"
[ -f "$ssh_dir/id_ed25519" ] || ssh-keygen -q -t ed25519 -N '' -C 'learner@linuxcourse' -f "$ssh_dir/id_ed25519"
# ssh-copy-id logs in with the password once. A person types "learner" at the prompt; this
# script answers through SSH_ASKPASS instead (sshpass isn't installed).
askpass=$(mktemp)
trap 'rm -f "$askpass"' EXIT
printf '#!/bin/sh\necho learner\n' > "$askpass"
chmod 700 "$askpass"
SSH_ASKPASS=$askpass SSH_ASKPASS_REQUIRE=force \
    ssh-copy-id -i "$ssh_dir/id_ed25519.pub" -o StrictHostKeyChecking=accept-new peer </dev/null >/dev/null 2>&1
ssh -o BatchMode=yes -o ConnectTimeout=10 peer true </dev/null
