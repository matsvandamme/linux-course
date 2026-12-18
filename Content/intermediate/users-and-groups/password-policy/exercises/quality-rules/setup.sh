set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace password-policy
getent passwd carol >/dev/null || useradd -m -s /bin/bash carol
echo 'carol:Carol-practice-2024' | chpasswd 2>/dev/null
chage -m 0 carol
# This image lacks cracklib's word list, which would make every password fail the
# dictionary check; the lesson explains this drop-in.
install -d -m 0755 /etc/security/pwquality.conf.d
printf '%s\n' \
    '# Linux course: the cracklib dictionary (package cracklib-runtime) is not' \
    '# installed in this container, so the dictionary check is switched off.' \
    'dictcheck = 0' > /etc/security/pwquality.conf.d/00-course-dictcheck.conf
chmod 0644 /etc/security/pwquality.conf.d/00-course-dictcheck.conf
