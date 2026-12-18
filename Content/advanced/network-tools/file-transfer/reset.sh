set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh

# Put ~/.ssh back exactly as it was when this lesson was first opened (setup saved it, then
# installed a key for the peer). The copy lives in the home volume, because Reset Lesson
# recreates the lab container and the peer for networking labs.
snap=$LEARNER_HOME/.local/state/linuxcourse/network-tools/file-transfer
if [ -e "$snap/.saved" ]; then
    rm -rf -- "$LEARNER_HOME/.ssh"
    if [ -d "$snap/dot-ssh" ]; then
        cp -a -- "$snap/dot-ssh" "$LEARNER_HOME/.ssh"
    fi
fi
