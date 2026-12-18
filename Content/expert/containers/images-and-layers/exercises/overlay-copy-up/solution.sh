set -euo pipefail
ws=/home/learner/lessons/images-and-layers
task=$(sudo cat /var/lib/linuxcourse/containers/images-overlay)
edit=$(sed -n 's/^edit=//p' <<< "$task"); remove=$(sed -n 's/^remove=//p' <<< "$task"); mark=$(sed -n 's/^mark=//p' <<< "$task")
mkdir -p "$ws/upper" "$ws/work" "$ws/merged"
sudo mount -t overlay overlay -o "lowerdir=$ws/layers/base,upperdir=$ws/upper,workdir=$ws/work" "$ws/merged"
echo "$mark" | tee -a "$ws/merged/$edit" >/dev/null
rm "$ws/merged/$remove"
