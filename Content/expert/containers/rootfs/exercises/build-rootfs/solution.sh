set -euo pipefail
ws=/home/learner/lessons/rootfs
user=$(sed -n 's/^user=//p' "$ws/user.txt")
uid=$(sed -n 's/^uid=//p' "$ws/user.txt")
sudo rm -rf "$ws/rootfs"
mkdir -p "$ws/rootfs"/{bin,etc,proc,sys,dev,tmp,root}
cp /usr/bin/busybox "$ws/rootfs/bin/"
sudo chroot "$ws/rootfs" /bin/busybox --install -s /bin
printf 'root:x:0:0:root:/root:/bin/sh\n%s:x:%s:%s:%s:/tmp:/bin/sh\n' "$user" "$uid" "$uid" "$user" > "$ws/rootfs/etc/passwd"
