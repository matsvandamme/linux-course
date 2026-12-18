set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace ownership

# A user called visitor with a random UID, so the answer can't be copied. Keep an existing one.
if ! id -u visitor >/dev/null 2>&1; then
    uid=$(( 2000 + RANDOM % 1000 ))
    while getent passwd "$uid" >/dev/null; do uid=$(( 2000 + RANDOM % 1000 )); done
    useradd --no-create-home --no-user-group --shell /usr/sbin/nologin --uid "$uid" visitor
fi
