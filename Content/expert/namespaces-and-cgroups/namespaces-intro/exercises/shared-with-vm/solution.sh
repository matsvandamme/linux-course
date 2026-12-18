set -euo pipefail
# The initial namespaces have inode numbers 4026531832..4026531839.
for link in /proc/self/ns/*; do
    case $(basename "$link") in *_for_children) continue ;; esac
    inode=$(stat -L -c %i "$link")
    if [ "$inode" -ge 4026531830 ] && [ "$inode" -le 4026531845 ]; then
        basename "$link"
    fi
done | sort > /home/learner/lessons/namespaces-intro/shared.txt
