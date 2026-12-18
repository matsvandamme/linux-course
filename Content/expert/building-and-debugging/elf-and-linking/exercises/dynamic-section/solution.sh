set -euo pipefail
ws=/home/learner/lessons/elf-and-linking/runpath
needed=$(readelf -d "$ws/chime" | sed -n 's/.*Shared library: \[\(libtone[^]]*\)\].*/\1/p')
runpath=$(readelf -d "$ws/chime" | sed -n 's/.*Library runpath: \[\(.*\)\].*/\1/p')
prints=$("$ws/chime" | awk '{ print $3 }')
printf 'needed: %s\nrunpath: %s\nprints: %s\n' "$needed" "$runpath" "$prints" > "$ws/dynamic.txt"
