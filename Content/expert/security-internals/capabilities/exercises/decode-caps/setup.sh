set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace capabilities
install -d -m 755 /opt/si-capabilities
install -d -m 700 /var/lib/linuxcourse

# Already running? Then leave the randomised process alone.
if pgrep -x si-holder >/dev/null; then exit 0; fi

# A copy of sleep under its own name, so that "pgrep si-holder" finds exactly this process.
install -m 755 /usr/bin/sleep /opt/si-capabilities/si-holder

# Pick 4 of Docker's 14 default capabilities for the bounding set, and 2 of those 4 for the rest.
all=(chown dac_override fowner fsetid kill setgid setuid setpcap net_bind_service net_raw sys_chroot mknod audit_write setfcap)
mapfile -t pick < <(printf '%s\n' "${all[@]}" | shuf -n 4)
bnd="-all,+${pick[0]},+${pick[1]},+${pick[2]},+${pick[3]}"
act="+${pick[0]},+${pick[1]}"

setsid setpriv --reuid=learner --regid=learner --clear-groups \
    --inh-caps="$act" --ambient-caps="$act" --bounding-set="$bnd" \
    /opt/si-capabilities/si-holder infinity </dev/null >/dev/null 2>&1 &

for _ in $(seq 1 30); do
    pgrep -x si-holder >/dev/null && break
    sleep 0.1
done
pgrep -x si-holder >/dev/null
