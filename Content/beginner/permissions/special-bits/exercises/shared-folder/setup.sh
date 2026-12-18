set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace special-bits

# The team: a group called crew, with the learner as a member. reset.sh removes it.
getent group crew >/dev/null || groupadd crew
case " $(id -nG learner) " in
    *" crew "*) ;;
    *) usermod -aG crew learner ;;
esac
