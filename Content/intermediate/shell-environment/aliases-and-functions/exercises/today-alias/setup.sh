set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace aliases-and-functions

# Save the learner's startup files once, the first time this lesson is opened, so that reset.sh
# can put them back exactly. A file that doesn't exist yet is simply not copied.
snap=/var/lib/linuxcourse/shell-environment/aliases-and-functions
if [ ! -e "$snap/.saved" ]; then
    install -d -m 700 "$snap"
    for f in .bashrc .profile .bash_profile .bash_login .bash_logout .bash_aliases .inputrc; do
        rm -f -- "$snap/$f"
        if [ -e "$LEARNER_HOME/$f" ] || [ -L "$LEARNER_HOME/$f" ]; then
            cp -a -- "$LEARNER_HOME/$f" "$snap/$f"
        fi
    done
    touch "$snap/.saved"
fi
