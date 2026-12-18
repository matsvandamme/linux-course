set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace initramfs
ws=/home/learner/lessons/initramfs
rec=/var/lib/linuxcourse/kb-initramfs-sample

install -d -m 755 /var/lib/linuxcourse
if [ ! -s "$rec" ] || [ ! -s "$ws/sample.img" ]; then
    # name|path of a (made-up, empty) module inside the image
    pool=(virtio_blk:drivers/block nvme:drivers/nvme/host ahci:drivers/ata dm-crypt:drivers/md raid1:drivers/md
          xfs:fs/xfs btrfs:fs/btrfs usb-storage:drivers/usb/storage vfat:fs/fat ext4:fs/ext4)
    mapfile -t mods < <(printf '%s\n' "${pool[@]}" | shuf -n 3)
    comps=(gzip xz zstd)
    comp=${comps[$((RANDOM % 3))]}
    vendors=(GenuineIntel AuthenticAMD)
    vendor=${vendors[$((RANDOM % 2))]}
    kver="6.8.0-$((RANDOM % 40 + 20))-generic"

    tmp=$(mktemp -d)
    trap 'rm -rf "$tmp"' EXIT
    mkdir -p "$tmp/early/kernel/x86/microcode" "$tmp/main/usr/lib/modules/$kver/kernel" "$tmp/main/usr/bin" "$tmp/main/etc"
    echo "placeholder microcode, not real" > "$tmp/early/kernel/x86/microcode/$vendor.bin"
    names=()
    for m in "${mods[@]}"; do
        name=${m%%:*}; dir=${m#*:}
        mkdir -p "$tmp/main/usr/lib/modules/$kver/kernel/$dir"
        echo "placeholder, not a real kernel module" > "$tmp/main/usr/lib/modules/$kver/kernel/$dir/$name.ko"
        names+=("$name")
    done
    ln -s usr/lib "$tmp/main/lib"
    printf '#!/bin/sh\nexec /bin/sh\n' > "$tmp/main/init"; chmod 755 "$tmp/main/init"
    echo "kb-sample" > "$tmp/main/etc/hostname"
    (cd "$tmp/early" && find . | sort | cpio -o -H newc -R 0:0 2>/dev/null) > "$tmp/early.cpio"
    case $comp in
        gzip) cmd=(gzip -9) ;;
        xz)   cmd=(xz --check=crc32 -6) ;;
        zstd) cmd=(zstd -q -19) ;;
    esac
    (cd "$tmp/main" && find . | sort | cpio -o -H newc -R 0:0 2>/dev/null | "${cmd[@]}") > "$tmp/main.cpio"
    cat "$tmp/early.cpio" "$tmp/main.cpio" > "$ws/sample.img"
    chown learner:learner "$ws/sample.img"
    {
        echo "compression: $comp"
        echo "modules: $(printf '%s\n' "${names[@]}" | sort | paste -sd, -)"
        echo "microcode: $vendor"
    } > "$rec"
    chmod 600 "$rec"
fi
