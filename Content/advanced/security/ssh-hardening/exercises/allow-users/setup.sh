set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace ssh-hardening
ws=$LEARNER_HOME/lessons/ssh-hardening
install -d -m 755 /run/sshd
for u in sec-ops sec-guest; do
    if ! getent passwd "$u" >/dev/null; then
        useradd -m -s /bin/bash "$u"
        printf '%s:%s\n' "$u" "$(head -c 18 /dev/urandom | base64)" | chpasswd 2>/dev/null
    fi
done
# sec-guest already has a working key (a contractor whose job is over).
if [ ! -f "$ws/sec-guest_key" ]; then
    runuser -u learner -- ssh-keygen -q -t ed25519 -N '' -C 'sec-guest contractor' -f "$ws/sec-guest_key"
fi
install -d -m 700 -o sec-guest -g sec-guest /home/sec-guest/.ssh
install -m 600 -o sec-guest -g sec-guest "$ws/sec-guest_key.pub" /home/sec-guest/.ssh/authorized_keys
