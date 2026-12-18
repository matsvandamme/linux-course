set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace beyond-apt
tree=$LEARNER_HOME/lessons/beyond-apt/pm-greet
# The package's file tree, minus the DEBIAN/control file the learner writes.
install -d -o learner -g learner "$tree" "$tree/usr" "$tree/usr/bin"
cat > "$tree/usr/bin/pm-greet" <<'SCRIPT'
#!/bin/sh
echo "Hello, $(id -un)! This program came from a package you built yourself."
SCRIPT
chown learner:learner "$tree/usr/bin/pm-greet"
chmod 755 "$tree/usr/bin/pm-greet"
