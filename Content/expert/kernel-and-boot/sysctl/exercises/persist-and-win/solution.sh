set -euo pipefail
ws=/home/learner/lessons/sysctl
vfs=$(awk -F' *= *' '$1 == "vm.vfs_cache_pressure" { print $2 }' "$ws/wanted.txt")
swap=$(awk -F' *= *' '$1 == "vm.swappiness" { print $2 }' "$ws/wanted.txt")
printf '# Local tuning, sorts after every vendor file\nvm.vfs_cache_pressure = %s\nvm.swappiness = %s\n' "$vfs" "$swap" |
    sudo tee /etc/sysctl.d/99-kb-local.conf > /dev/null
