set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace tar
ws=$LEARNER_HOME/lessons/tar

install -d -o learner -g learner "$ws/restored"
if [ ! -f "$ws/restore-me.tar" ]; then
    tmp=$(mktemp -d)
    mkdir -p "$tmp/release/bin" "$tmp/release/shared" "$tmp/release/config"
    printf '#!/bin/sh\necho "deploying"\n' > "$tmp/release/bin/deploy.sh"
    printf 'Uploads land here.\n' > "$tmp/release/shared/upload.txt"
    printf 'port = 8080\n' > "$tmp/release/config/app.conf"
    chmod 775 "$tmp/release/bin/deploy.sh"
    chmod 666 "$tmp/release/shared/upload.txt"
    chmod 640 "$tmp/release/config/app.conf"
    chmod 755 "$tmp/release" "$tmp/release/bin" "$tmp/release/shared" "$tmp/release/config"
    tar -cf "$ws/restore-me.tar" --sort=name --owner=learner --group=learner -C "$tmp" release
    rm -rf -- "$tmp"
    chown learner:learner "$ws/restore-me.tar"
fi
