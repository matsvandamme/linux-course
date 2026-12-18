set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace environment-variables

# Save the learner's startup files once, the first time this lesson is opened, so that reset.sh
# can put them back exactly. A file that doesn't exist yet is simply not copied.
snap=/var/lib/linuxcourse/shell-environment/environment-variables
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

# A command in a folder that isn't on PATH. When it runs, it records the PATH it inherited.
ws=$LEARNER_HOME/lessons/environment-variables
install -d -o learner -g learner "$ws/bin"
cat > "$ws/bin/course-tip" <<'SCRIPT'
#!/bin/sh
# Records the PATH this program inherited, then prints a tip. Uses only shell builtins,
# so it still works when PATH is broken.
printf '%s\n' "$PATH" > /home/learner/lessons/environment-variables/path-seen.txt
echo "Tip: run 'type -a NAME' to see every place PATH finds a command called NAME."
SCRIPT
chown learner:learner "$ws/bin/course-tip"
chmod 755 "$ws/bin/course-tip"
