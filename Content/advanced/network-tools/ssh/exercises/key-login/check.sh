set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ssh_dir=$LEARNER_HOME/.ssh

# BatchMode: no password or passphrase prompts, so only a working key can log in.
if runuser -u "$LEARNER" -- ssh -o BatchMode=yes -o ConnectTimeout=10 peer true </dev/null >/dev/null 2>&1; then
    pass "Key login works: ssh proved you hold the private key, and peer never asked for a password."
fi

keys=$(find "$ssh_dir" -maxdepth 1 -type f -name 'id_*' ! -name '*.pub' 2>/dev/null)
[ -n "$keys" ] || fail "You don't have a key pair in ~/.ssh yet. Create one with ssh-keygen -t ed25519."
for key in $keys; do
    mode=$(stat -c %a "$key")
    case $mode in
        *00) ;;
        *) fail "$(pretty_path "$key") has mode $mode, so ssh refuses to use it: a private key must be readable by you alone (chmod 600)." ;;
    esac
done
if ! runuser -u "$LEARNER" -- ssh-keygen -F peer >/dev/null 2>&1; then
    fail "ssh doesn't know peer's host key yet, so it can't connect without asking. Connect once with ssh peer and answer yes."
fi
probe=$(runuser -u "$LEARNER" -- ssh -o BatchMode=yes -o ConnectTimeout=10 -o PreferredAuthentications=none peer true </dev/null 2>&1)
if ! printf '%s\n' "$probe" | grep 'Permission denied' >/dev/null; then
    fail "ssh couldn't reach peer at all. Is the lab running? Try ping peer."
fi
fail "You have a key, but peer doesn't accept it yet. Install the public key on peer with ssh-copy-id (the password is learner)."
