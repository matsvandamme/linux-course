set -euo pipefail
ws=/home/learner/lessons/capabilities/tool
# Find out which operation fails, then map it to a capability with capabilities(7).
out=$("$ws/tool" 2>&1 || true)
case $out in
    *SOCK_RAW*) cap=cap_net_raw ;;
    *chown*)    cap=cap_chown ;;
    *kill*)     cap=cap_kill ;;
    *chmod*)    cap=cap_fowner ;;
    *) echo "unexpected output: $out" >&2; exit 1 ;;
esac
sudo setcap "$cap=ep" "$ws/tool"
