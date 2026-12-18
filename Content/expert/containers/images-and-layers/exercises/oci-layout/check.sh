set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh

rec=/var/lib/linuxcourse/containers/images-token
[ -f "$rec" ] || fail "The exercise isn't set up. Use Reset Lesson to prepare it."
token=$(cat "$rec")
img=$LEARNER_HOME/lessons/images-and-layers/image

[ -d "$img" ] || fail "There's no folder ~/lessons/images-and-layers/image yet. Build the OCI image layout there."
[ -f "$img/oci-layout" ] || fail "The image folder has no oci-layout file. It must hold {\"imageLayoutVersion\": \"1.0.0\"}."
jq -e '.imageLayoutVersion | type == "string"' "$img/oci-layout" >/dev/null 2>&1 || fail "oci-layout must be a JSON object with an imageLayoutVersion string."
[ -d "$img/blobs/sha256" ] || fail "The image folder has no blobs/sha256 directory."
[ -f "$img/index.json" ] || fail "The image folder has no index.json."
jq -e '.schemaVersion == 2 and (.manifests | type == "array" and length >= 1)' "$img/index.json" >/dev/null 2>&1 || fail "index.json must be JSON with \"schemaVersion\": 2 and a non-empty \"manifests\" list."

# Verify one descriptor: digest format, blob file, size and hash. Sets BLOB to the blob's path.
BLOB=
verify_blob() {
    local label=$1 digest=$2 size=$3 hex path
    if [[ ! $digest =~ ^sha256:([0-9a-f]{64})$ ]]; then
        fail "The digest of the $label is \"$digest\". It must be sha256: followed by 64 lowercase hex digits."
    fi
    hex=${BASH_REMATCH[1]}
    path=$img/blobs/sha256/$hex
    [ -f "$path" ] || fail "The $label points to sha256:${hex:0:12}..., but blobs/sha256/ has no file with that name."
    [ "$(stat -c %s "$path")" = "$size" ] || fail "The $label says its size is $size bytes, but the blob has $(stat -c %s "$path")."
    [ "$(sha256sum < "$path" | cut -d' ' -f1)" = "$hex" ] || fail "The blob named ${hex:0:12}... doesn't hash to its own name. Did you change it after naming it?"
    BLOB=$path
}

mdigest=$(jq -r '[.manifests[] | select(.mediaType == "application/vnd.oci.image.manifest.v1+json")][0].digest // empty' "$img/index.json")
msize=$(jq -r '[.manifests[] | select(.mediaType == "application/vnd.oci.image.manifest.v1+json")][0].size // empty' "$img/index.json")
[ -n "$mdigest" ] || fail "index.json lists no descriptor with mediaType application/vnd.oci.image.manifest.v1+json."
verify_blob "manifest (from index.json)" "$mdigest" "$msize"
man=$BLOB
jq -e '.schemaVersion == 2 and (.config | type == "object") and (.layers | type == "array" and length >= 1)' "$man" >/dev/null 2>&1 || fail "The manifest must have \"schemaVersion\": 2, a \"config\" descriptor and a non-empty \"layers\" list."
[ "$(jq -r '.config.mediaType' "$man")" = "application/vnd.oci.image.config.v1+json" ] || fail "The manifest's config descriptor must have mediaType application/vnd.oci.image.config.v1+json."
verify_blob "config (from the manifest)" "$(jq -r '.config.digest' "$man")" "$(jq -r '.config.size' "$man")"
cfg=$BLOB

arch=$(dpkg --print-architecture)
jq -e --arg a "$arch" '.architecture == $a' "$cfg" >/dev/null 2>&1 || fail "The config's architecture must be \"$arch\", the architecture of this machine (dpkg --print-architecture)."
jq -e '.os == "linux"' "$cfg" >/dev/null 2>&1 || fail "The config's os must be \"linux\"."
jq -e '.rootfs.type == "layers" and (.rootfs.diff_ids | type == "array")' "$cfg" >/dev/null 2>&1 || fail "The config needs a rootfs object with \"type\": \"layers\" and a diff_ids list."
n=$(jq '.layers | length' "$man")
[ "$(jq '.rootfs.diff_ids | length' "$cfg")" = "$n" ] || fail "The manifest has $n layer(s), but the config's rootfs.diff_ids lists $(jq '.rootfs.diff_ids | length' "$cfg")."

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir "$tmp/root"
for ((i = 0; i < n; i++)); do
    mt=$(jq -r ".layers[$i].mediaType" "$man")
    verify_blob "layer $((i + 1))" "$(jq -r ".layers[$i].digest" "$man")" "$(jq -r ".layers[$i].size" "$man")"
    layer=$BLOB
    case $mt in
        application/vnd.oci.image.layer.v1.tar) stream() { cat "$layer"; } ;;
        application/vnd.oci.image.layer.v1.tar+gzip) stream() { gzip -dc "$layer"; } ;;
        *) fail "Layer $((i + 1)) has mediaType \"$mt\". Use application/vnd.oci.image.layer.v1.tar (or the +gzip variant)." ;;
    esac
    diff=$(stream 2>/dev/null | sha256sum | cut -d' ' -f1)
    [ "$(jq -r ".rootfs.diff_ids[$i]" "$cfg")" = "sha256:$diff" ] || fail "diff_ids[$i] in the config isn't the SHA-256 of the *uncompressed* tar of layer $((i + 1))."
    stream 2>/dev/null | tar -x --no-same-owner -C "$tmp/root" 2>/dev/null || fail "Layer $((i + 1)) isn't a readable tar archive."
done

[ -f "$tmp/root/etc/ct-token" ] || fail "The image is valid, but its layers don't contain /etc/ct-token. Put the file in the layer before you pack it."
got=$(tr -d '[:space:]' < "$tmp/root/etc/ct-token")
[ "$got" = "$token" ] || fail "/etc/ct-token is in the image, but its content isn't the token from token.txt."
pass "A valid OCI image: every digest and size matches, the config's diff_ids agree with the layers, and applying the $n layer(s) yields /etc/ct-token with your token."
