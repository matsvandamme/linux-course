set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace switching-users
getent passwd bob >/dev/null || useradd -m -s /bin/bash -c "Bob Builder" bob
echo 'bob:builder' | chpasswd 2>/dev/null
if ! grep -q 'login-marker' /home/bob/.profile 2>/dev/null; then
    printf '\n# Linux course: leave a marker whenever a login shell starts.\ntouch "$HOME/.login-marker"\n' >> /home/bob/.profile
    chown bob:bob /home/bob/.profile
fi
rm -f /home/bob/.login-marker
