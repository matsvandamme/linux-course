set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace managing-groups
for u in alice bob; do
    getent passwd "$u" >/dev/null || useradd -m -s /bin/bash "$u"
done
# dave is the account the lesson text works with: a member of audio and video.
getent passwd dave >/dev/null || useradd -m -s /bin/bash dave
usermod -G audio,video dave
