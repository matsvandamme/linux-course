set -euo pipefail
ws=/home/learner/lessons/sysctl
# Namespaced: UTS (hostname, domainname), IPC (shm*, msg*, sem, fs.mqueue.*) and net.*
grep -E '^(kernel\.(hostname|domainname|shm[a-z]*|msg[a-z]*|sem)|fs\.mqueue\.|net\.)' "$ws/sort-me.txt" > "$ws/namespaced.txt"
