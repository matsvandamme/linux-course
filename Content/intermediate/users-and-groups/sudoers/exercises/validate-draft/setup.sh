set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace sudoers
getent passwd carol >/dev/null || useradd -m -s /bin/bash carol
draft=$LEARNER_HOME/lessons/sudoers/backup
if [ ! -e "$draft" ]; then
    printf '# carol runs the nightly backup with rsync, without a password prompt.\ncarol ALL=(root) NOPASSWD /usr/bin/rsync\n' > "$draft"
    chown learner:learner "$draft"
    chmod 0644 "$draft"
fi
