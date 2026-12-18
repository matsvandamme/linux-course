set -euo pipefail
export GNUPGHOME=/home/learner/lessons/integrity/gnupg
cd /home/learner/lessons/integrity
gpg --batch --passphrase '' --quick-generate-key 'Sec Release <release@linuxcourse.test>' ed25519 sign never 2>/dev/null
gpg --batch --yes --local-user release@linuxcourse.test --detach-sign --output announce.txt.sig announce.txt
gpg --batch --yes --armor --export release@linuxcourse.test > release-key.asc
gpg --verify announce.txt.sig announce.txt 2>/dev/null
