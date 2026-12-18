set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh

snap=/var/lib/linuxcourse/shell-environment/aliases-and-functions
files=(.bashrc .profile .bash_profile .bash_login .bash_logout .bash_aliases .inputrc)

# 1. Put the startup files back exactly as setup saved them when this lesson was first opened.
#    A file that didn't exist then is removed.
if [ -e "$snap/.saved" ]; then
    for f in "${files[@]}"; do
        rm -f -- "$LEARNER_HOME/$f"
        if [ -e "$snap/$f" ] || [ -L "$snap/$f" ]; then
            cp -a -- "$snap/$f" "$LEARNER_HOME/$f"
        fi
    done
fi

# 2. Safety net: a new login shell must start cleanly. If it reports errors (for example because
#    the saved copies were lost when the container was recreated), set the files aside next to
#    the saved copies and restore Ubuntu's defaults from /etc/skel.
rc=0
out=$(cd / && timeout 10 runuser -u "$LEARNER" -- env -i HOME="$LEARNER_HOME" TERM=xterm-256color LANG=C.UTF-8 \
    PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin \
    bash -lic true 2>&1 >/dev/null </dev/null) || rc=$?
errors=$(printf '%s\n' "$out" | awk 'NF && !/cannot set terminal process group|no job control in this shell/')
if [ "$rc" -ne 0 ] || [ -n "$errors" ]; then
    aside=$snap/set-aside-$(date +%Y%m%d-%H%M%S)
    install -d -m 700 "$aside"
    for f in "${files[@]}"; do
        if [ -e "$LEARNER_HOME/$f" ] || [ -L "$LEARNER_HOME/$f" ]; then
            mv -- "$LEARNER_HOME/$f" "$aside/"
        fi
    done
    for f in .bashrc .profile .bash_logout; do
        install -o "$LEARNER" -g "$LEARNER" -m 644 "/etc/skel/$f" "$LEARNER_HOME/$f"
    done
fi
