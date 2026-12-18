set -euo pipefail
ws=/home/learner/lessons/container-runtimes
task=$(sudo cat /var/lib/linuxcourse/containers/runtimes-config)
get() { sed -n "s/^$1=//p" <<< "$task"; }
caps=$(get caps)
jq -n --arg host "$(get hostname)" --argjson mem "$(( $(get memory_mib) * 1048576 ))" --argjson pids "$(get pids)" \
    --arg sleep "$(get sleep)" --arg caps "$caps" '
  ($caps | split(",")) as $c |
  { ociVersion: "1.0.2",
    process: { terminal: false, user: { uid: 0, gid: 0 }, args: ["/bin/sleep", $sleep], env: ["PATH=/bin"], cwd: "/",
               capabilities: { bounding: $c, effective: $c, permitted: $c }, noNewPrivileges: true },
    root: { path: "rootfs", readonly: true },
    hostname: $host,
    mounts: [ { destination: "/proc", type: "proc", source: "proc" } ],
    linux: { namespaces: [ {type: "pid"}, {type: "network"}, {type: "mount"}, {type: "ipc"}, {type: "uts"} ],
             resources: { memory: { limit: $mem }, pids: { limit: $pids } } } }' > "$ws/bundle/config.json"
