set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace container-runtimes
rec=/var/lib/linuxcourse/containers
install -d -m 700 /var/lib/linuxcourse "$rec"
if [ ! -s "$rec/runtimes-config" ]; then
    words=(otter heron lynx badger falcon marten ibis stoat)
    mem=(64 96 128 192)
    allcaps=(CAP_CHOWN CAP_DAC_OVERRIDE CAP_FOWNER CAP_KILL CAP_SETGID CAP_SETUID CAP_NET_BIND_SERVICE CAP_NET_RAW CAP_SYS_CHROOT CAP_MKNOD CAP_SETFCAP CAP_AUDIT_WRITE)
    n=$(( 100 + RANDOM % 900 ))
    {
        printf 'hostname=ct-%s-%s\n' "${words[$(( RANDOM % ${#words[@]} ))]}" "$n"
        printf 'memory_mib=%s\n' "${mem[$(( RANDOM % ${#mem[@]} ))]}"
        printf 'pids=%s\n' "$(( 16 + RANDOM % 49 ))"
        printf 'sleep=%s\n' "$(( 1000 + RANDOM % 9000 ))"
        printf 'caps=%s\n' "$(printf '%s\n' "${allcaps[@]}" | shuf -n 3 | sort | paste -sd, -)"
    } > "$rec/runtimes-config"
    chmod 600 "$rec/runtimes-config"
fi
bundle=$WORKSPACE/bundle
if [ ! -x "$bundle/rootfs/bin/busybox" ]; then
    rm -rf "$bundle"
    mkdir -p "$bundle"/rootfs/{bin,etc,proc,sys,dev,tmp}
    cp /usr/bin/busybox "$bundle/rootfs/bin/busybox"
    chroot "$bundle/rootfs" /bin/busybox --install -s /bin
    printf 'root:x:0:0:root:/root:/bin/sh\n' > "$bundle/rootfs/etc/passwd"
    chown -R learner:learner "$bundle"
fi
h=$(sed -n 's/^hostname=//p' "$rec/runtimes-config")
m=$(sed -n 's/^memory_mib=//p' "$rec/runtimes-config")
p=$(sed -n 's/^pids=//p' "$rec/runtimes-config")
z=$(sed -n 's/^sleep=//p' "$rec/runtimes-config")
c=$(sed -n 's/^caps=//p' "$rec/runtimes-config")
cat > "$WORKSPACE/task.txt" <<EOF
Write $WORKSPACE/bundle/config.json (the rootfs is already in the bundle) so that the container:
  - has the hostname          $h
  - may use at most           $m MiB of memory
  - may hold at most          $p processes
  - runs the command          /bin/sleep $z
  - has exactly these capabilities in the bounding, effective and permitted sets:
                              ${c//,/ }
  - has a read-only root filesystem, no_new_privs set, and runs as uid 0, gid 0
  - gets a proc filesystem on /proc
  - runs in new pid, network, mount, ipc and uts namespaces
EOF
chown learner:learner "$WORKSPACE/task.txt"
cat > "$WORKSPACE/example-config.json" <<'EOJSON'
{
  "ociVersion": "1.0.2",
  "process": {
    "terminal": false,
    "user": { "uid": 0, "gid": 0 },
    "args": ["/bin/sh", "-c", "echo hello from the container"],
    "env": ["PATH=/bin:/usr/bin", "TERM=xterm"],
    "cwd": "/",
    "capabilities": {
      "bounding": ["CAP_KILL", "CAP_NET_BIND_SERVICE"],
      "effective": ["CAP_KILL", "CAP_NET_BIND_SERVICE"],
      "permitted": ["CAP_KILL", "CAP_NET_BIND_SERVICE"]
    },
    "noNewPrivileges": true
  },
  "root": { "path": "rootfs", "readonly": true },
  "hostname": "ct-example",
  "mounts": [
    { "destination": "/proc", "type": "proc", "source": "proc" },
    { "destination": "/dev", "type": "tmpfs", "source": "tmpfs",
      "options": ["nosuid", "strictatime", "mode=755", "size=65536k"] },
    { "destination": "/sys", "type": "sysfs", "source": "sysfs",
      "options": ["nosuid", "noexec", "nodev", "ro"] }
  ],
  "linux": {
    "namespaces": [
      { "type": "pid" }, { "type": "network" }, { "type": "ipc" },
      { "type": "uts" }, { "type": "mount" }, { "type": "cgroup" }
    ],
    "resources": {
      "memory": { "limit": 134217728 },
      "pids": { "limit": 32 },
      "cpu": { "quota": 50000, "period": 100000 }
    },
    "maskedPaths": ["/proc/kcore", "/proc/keys"],
    "readonlyPaths": ["/proc/sys"]
  }
}
EOJSON
chown learner:learner "$WORKSPACE/example-config.json"
