set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace file-transfer
ws=$LEARNER_HOME/lessons/file-transfer

# 1. Save ~/.ssh once, the first time this lesson is opened, so that reset.sh can restore it.
state=$LEARNER_HOME/.local/state
for dir in "$LEARNER_HOME/.local" "$state"; do
    [ -d "$dir" ] || install -d -o "$LEARNER" -g "$LEARNER" "$dir"
done
snap=$state/linuxcourse/network-tools/file-transfer
if [ ! -e "$snap/.saved" ]; then
    install -d -m 700 "$state/linuxcourse" "$state/linuxcourse/network-tools"
    rm -rf -- "$snap"
    install -d -m 700 "$snap"
    if [ -d "$LEARNER_HOME/.ssh" ]; then
        cp -a -- "$LEARNER_HOME/.ssh" "$snap/dot-ssh"
    fi
    touch "$snap/.saved"
fi

# 2. Key login to the peer, so that scp, sftp -b and rsync need no password (the SSH lesson
#    teaches the steps). Everything happens as the learner, and the peer is only touched
#    through SSH. If it fails, the learner can still type the password "learner".
as_learner() { runuser -u "$LEARNER" -- "$@"; }
ssh_dir=$LEARNER_HOME/.ssh
[ -d "$ssh_dir" ] || install -d -m 700 -o "$LEARNER" -g "$LEARNER" "$ssh_dir"
if ! as_learner ssh-keygen -F peer >/dev/null 2>&1; then
    # The peer runs the same image, so its host key is this container's own: trusted, not guessed.
    printf "peer %s\n" "$(cut -d" " -f1,2 /etc/ssh/ssh_host_ed25519_key.pub)" | as_learner tee -a "$ssh_dir/known_hosts" >/dev/null
fi
if ! as_learner ssh -o BatchMode=yes -o ConnectTimeout=5 peer true </dev/null >/dev/null 2>&1; then
    if [ ! -f "$ssh_dir/id_ed25519" ]; then
        as_learner ssh-keygen -q -t ed25519 -N "" -C learner@linuxcourse -f "$ssh_dir/id_ed25519" </dev/null
    fi
    askpass=$(mktemp)
    printf "#!/bin/sh\necho learner\n" > "$askpass"
    chmod 755 "$askpass"
    for attempt in 1 2 3 4 5 6 7 8 9 10; do
        if as_learner env SSH_ASKPASS="$askpass" SSH_ASKPASS_REQUIRE=force \
            ssh-copy-id -i "$ssh_dir/id_ed25519.pub" -o ConnectTimeout=5 peer </dev/null >/dev/null 2>&1 \
            && as_learner ssh -o BatchMode=yes -o ConnectTimeout=5 peer true </dev/null >/dev/null 2>&1; then
            break
        fi
        sleep 1
    done
    rm -f "$askpass"
fi

# 3. A small website to mirror with rsync (index.html carries a token that changes after every reset).
if [ ! -f "$ws/site/index.html" ]; then
    install -d -o "$LEARNER" -g "$LEARNER" "$ws/site" "$ws/site/css" "$ws/site/blog"
    token=$(head -c 12 /dev/urandom | od -An -tx1 | tr -d ' \n')
    printf '<!doctype html>\n<title>My site</title>\n<!-- build %s -->\n<h1>Welcome</h1>\n' "$token" > "$ws/site/index.html"
    printf 'body { font-family: sans-serif; }\n' > "$ws/site/css/style.css"
    printf '<h1>First post</h1>\n' > "$ws/site/blog/first-post.html"
    printf '<h1>Second post</h1>\n' > "$ws/site/blog/second-post.html"
    chown -R "$LEARNER:$LEARNER" "$ws/site"
fi
