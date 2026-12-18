set -euo pipefail
# Compare the fingerprint the peer offers with the one its administrator published. Here the
# peer was built from the same image as this container, so its host key is our own.
offered=$(ssh-keyscan -t ed25519 peer 2>/dev/null | ssh-keygen -lf - | awk '{print $2}')
published=$(ssh-keygen -lf /etc/ssh/ssh_host_ed25519_key.pub | awk '{print $2}')
[ -n "$offered" ] && [ "$offered" = "$published" ]
# Then connect once and let ssh record the key (BatchMode: no password prompt, so the login
# itself fails, but the host key is saved as soon as the key exchange succeeds).
install -d -m 700 /home/learner/.ssh
ssh -o StrictHostKeyChecking=accept-new -o BatchMode=yes -o ConnectTimeout=10 peer true </dev/null 2>/dev/null || true
ssh-keygen -F peer >/dev/null
