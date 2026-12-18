set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace sysctl
ws=/home/learner/lessons/sysctl
rec=/var/lib/linuxcourse/kb-sysctl-persist

install -d -m 755 /var/lib/linuxcourse
if [ ! -s "$rec" ] || [ ! -s "$ws/wanted.txt" ] || ! ls /usr/lib/sysctl.d/*-kb-vendor.conf >/dev/null 2>&1; then
    rm -f /usr/lib/sysctl.d/*-kb-vendor.conf /etc/sysctl.d/*kb*.conf /run/sysctl.d/*kb*.conf
    num=$((RANDOM % 36 + 55))                  # 55..90: the vendor file's two-digit prefix
    vendor=$((RANDOM % 50 + 100))              # the vendor's value for vfs_cache_pressure
    want_vfs=$((RANDOM % 40 + 40))             # 40..79, never the vendor's value
    want_swap=$((RANDOM % 25 + 1))
    file=/usr/lib/sysctl.d/${num}-kb-vendor.conf
    cat > "$file" <<CONF
# Defaults shipped by the (imaginary) kb-tuning package. Don't edit: a package update replaces it.
vm.vfs_cache_pressure = $vendor
CONF
    chmod 644 "$file"
    {
        echo "file=$file"
        echo "sum=$(sha256sum "$file" | cut -d' ' -f1)"
        echo "vfs=$want_vfs"
        echo "swap=$want_swap"
    } > "$rec"
    chmod 600 "$rec"
    cat > "$ws/wanted.txt" <<TXT
These settings must be in force after the next boot:

vm.vfs_cache_pressure = $want_vfs
vm.swappiness = $want_swap
TXT
    chown learner:learner "$ws/wanted.txt"
fi
