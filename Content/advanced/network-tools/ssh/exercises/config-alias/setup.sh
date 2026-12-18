set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace ssh

# Save ~/.ssh once, the first time this lesson is opened, so that reset.sh can restore it.
# Only the last directory is root's; the ones above it stay the learner's (less, for example,
# keeps its history in ~/.local/state).
state=$LEARNER_HOME/.local/state
for dir in "$LEARNER_HOME/.local" "$state"; do
    [ -d "$dir" ] || install -d -o "$LEARNER" -g "$LEARNER" "$dir"
done
snap=$state/linuxcourse/network-tools/ssh
if [ ! -e "$snap/.saved" ]; then
    install -d -m 700 "$state/linuxcourse" "$state/linuxcourse/network-tools"
    rm -rf -- "$snap"
    install -d -m 700 "$snap"
    if [ -d "$LEARNER_HOME/.ssh" ]; then
        cp -a -- "$LEARNER_HOME/.ssh" "$snap/dot-ssh"
    fi
    touch "$snap/.saved"
fi
