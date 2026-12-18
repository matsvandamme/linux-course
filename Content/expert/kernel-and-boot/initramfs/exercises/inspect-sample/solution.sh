set -euo pipefail
ws=/home/learner/lessons/initramfs
img=$ws/sample.img
blocks=$(cpio -t < "$img" 2>&1 >/dev/null | awk '/blocks/ { print $1 }')
kind=$(dd if="$img" bs=512 skip="$blocks" status=none | file -b - )
case $kind in
    gzip*) comp=gzip ;;
    XZ*) comp=xz ;;
    Zstandard*) comp=zstd ;;
    *) echo "unknown: $kind" >&2; exit 1 ;;
esac
modules=$(lsinitramfs "$img" | awk -F/ '/\.ko$/ { sub(/\.ko$/, "", $NF); print $NF }' | sort | paste -sd, -)
vendor=$(lsinitramfs "$img" | awk -F/ '/microcode\/.*\.bin$/ { sub(/\.bin$/, "", $NF); print $NF }')
{
    echo "compression: $comp"
    echo "modules: $modules"
    echo "microcode: $vendor"
} > "$ws/answers.txt"
