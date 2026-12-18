set -euo pipefail
sfdisk -q /home/learner/lessons/partitions/disk.img <<'TABLE'
label: gpt
size=64MiB, type=U, name=esp
size=128MiB, type=L, name=root
type=S, name=swap
TABLE
