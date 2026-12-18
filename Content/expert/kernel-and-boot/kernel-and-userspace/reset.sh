set -euo pipefail
# Forget the random configuration file name; the next setup picks a new one.
rm -f /var/lib/linuxcourse/kb-userspace-lookup
# A learner may have created the file kb-lookup asks for, to see it succeed.
rm -f /etc/kb-[0-9a-f][0-9a-f][0-9a-f][0-9a-f].conf
