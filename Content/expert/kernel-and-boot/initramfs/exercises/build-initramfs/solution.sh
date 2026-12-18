set -euo pipefail
ws=/home/learner/lessons/initramfs
banner=$(head -n 1 "$ws/banner.txt")
cd "$ws"
sudo rm -rf root
mkdir -p root/bin root/dev root/proc root/sys
cp /usr/bin/busybox root/bin/busybox
printf '%s\n' '#!/bin/busybox sh' '/bin/busybox --install -s /bin' \
    'mount -t proc proc /proc' 'mount -t sysfs sysfs /sys' 'mount -t devtmpfs devtmpfs /dev' \
    "echo $banner" 'exec sh' > root/init
chmod +x root/init
sudo mknod root/dev/console c 5 1
(cd root && find . | cpio -o -H newc -R 0:0 2>/dev/null | gzip -9 > ../kb.cpio.gz)
