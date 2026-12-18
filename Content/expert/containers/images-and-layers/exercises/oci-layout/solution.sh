set -euo pipefail
ws=/home/learner/lessons/images-and-layers
cd "$ws"
rm -rf image build
mkdir -p build/layer/etc image/blobs/sha256
cp token.txt build/layer/etc/ct-token
tar --sort=name --owner=0 --group=0 --numeric-owner --mtime=@0 -C build/layer -cf build/layer.tar .
put() { d=$(sha256sum "$1" | cut -d' ' -f1); mv "$1" "image/blobs/sha256/$d"; echo "$d"; }
layer=$(sha256sum build/layer.tar | cut -d' ' -f1)
lsize=$(stat -c %s build/layer.tar)
put build/layer.tar > /dev/null
jq -n --arg arch "$(dpkg --print-architecture)" --arg d "sha256:$layer" \
    '{architecture: $arch, os: "linux", config: {Cmd: ["/bin/sh"]}, rootfs: {type: "layers", diff_ids: [$d]}}' > build/config.json
cfg=$(sha256sum build/config.json | cut -d' ' -f1); csize=$(stat -c %s build/config.json)
put build/config.json > /dev/null
jq -n --arg c "sha256:$cfg" --argjson cs "$csize" --arg l "sha256:$layer" --argjson ls "$lsize" \
    '{schemaVersion: 2, mediaType: "application/vnd.oci.image.manifest.v1+json", config: {mediaType: "application/vnd.oci.image.config.v1+json", digest: $c, size: $cs}, layers: [{mediaType: "application/vnd.oci.image.layer.v1.tar", digest: $l, size: $ls}]}' > build/manifest.json
man=$(sha256sum build/manifest.json | cut -d' ' -f1); msize=$(stat -c %s build/manifest.json)
put build/manifest.json > /dev/null
jq -n --arg m "sha256:$man" --argjson s "$msize" \
    '{schemaVersion: 2, manifests: [{mediaType: "application/vnd.oci.image.manifest.v1+json", digest: $m, size: $s}]}' > image/index.json
echo '{"imageLayoutVersion": "1.0.0"}' > image/oci-layout
rm -rf build
