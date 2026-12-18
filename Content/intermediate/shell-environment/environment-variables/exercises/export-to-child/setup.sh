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

# A small program that writes down whether COURSE_LEVEL reached its environment.
ws=$LEARNER_HOME/lessons/environment-variables
cat > "$ws/report" <<'SCRIPT'
#!/bin/sh
# Reports whether COURSE_LEVEL is in the environment this program received from its parent.
out=/home/learner/lessons/environment-variables/report.txt
if [ -n "${COURSE_LEVEL+set}" ]; then
    printf 'COURSE_LEVEL=%s\n' "$COURSE_LEVEL" > "$out"
    echo "I received COURSE_LEVEL=$COURSE_LEVEL from my parent."
else
    printf 'COURSE_LEVEL is not in my environment\n' > "$out"
    echo "COURSE_LEVEL isn't in my environment."
fi
SCRIPT
chown learner:learner "$ws/report"
chmod 755 "$ws/report"
