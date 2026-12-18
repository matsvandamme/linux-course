# Images and layers

You've run a container from a directory. A real container starts from an **image**, and an image isn't a disk image or a snapshot of a running system. It's a few JSON files and some tar archives, stored by the hash of their contents. When Docker "pulls" an image, it downloads exactly those files. In this lesson you'll build one by hand in the format of the Open Container Initiative (OCI), and then see how a runtime turns its layers into a container's root filesystem with an overlay mount.

## The lab: why this one has SYS_ADMIN

Building the image needs nothing special. The second half does: mounting an overlay filesystem is a privileged operation. So this lesson runs in the lab with `CAP_SYS_ADMIN` (the same one you used in *Creating namespaces*), which makes it possible to run a real overlay mount and not only talk about one.

## An image is a tree of hashes

The OCI image layout is a plain directory with three things in it: a marker file, an index, and a store of blobs. A blob is a file that's named by the SHA-256 hash of its own content:

```text
image/
├── oci-layout                    marker: {"imageLayoutVersion": "1.0.0"}
├── index.json                    the entry point: which manifests are here
└── blobs/
    └── sha256/
        ├── <hash of the manifest>
        ├── <hash of the config>
        └── <hash of each layer>
```

Everything points to everything else by a **descriptor**: a small JSON object with a `mediaType` (what kind of thing it points at), a `digest` (`sha256:` plus the 64 hex digits of the hash) and a `size` in bytes. The chain goes like this:

1. **`index.json`** has a list of descriptors of *manifests*. Its `mediaType` is `application/vnd.oci.image.index.v1+json`. (One index can list one image for every CPU architecture.)
2. The **manifest** (`application/vnd.oci.image.manifest.v1+json`) has one descriptor for the image's *config* and an ordered list of descriptors for its *layers*, base layer first.
3. The **config** (`application/vnd.oci.image.config.v1+json`) says which `architecture` and `os` the image is for, what to run by default (`Cmd`, `Env`, ...), and, under `rootfs.diff_ids`, the hash of each layer *as an uncompressed tar*.
4. Each **layer** is a tar archive of the files that layer adds, changes or removes. Its media type is `application/vnd.oci.image.layer.v1.tar`, or `...tar+gzip` when it's compressed, which is what you find in nearly every image you pull.

Because every pointer is a hash of the thing it points to, the whole image is verified by one hash: change a single byte in a layer, and its digest changes, so the manifest's digest changes, so the index changes. That's also why two images that share a base layer share the *same blob*, and why a registry can store it once.

## Layers are tar files of changes

A layer holds a **changeset**: the files this step added or modified, as they're to appear in the final tree. To delete a file that an earlier layer created, the layer can't just leave it out. Instead it contains an empty file called a **whiteout**, named `.wh.` plus the name of the file to delete: `etc/.wh.ct-old` means "remove `etc/ct-old`". Applying a layer means extracting its tar over the layers below it, except that whiteouts delete instead of being extracted.

You'll build an image with two layers. The first adds two files. The second adds a new file and deletes one of the first layer's:

```console verify=output
$ rm -rf ~/lessons/images-and-layers/demo
$ mkdir -p ~/lessons/images-and-layers/demo/{l1/etc,l2/etc}
$ cd ~/lessons/images-and-layers/demo
$ echo "hello from layer one" > l1/etc/ct-hello
$ echo "obsolete" > l1/etc/ct-old
$ echo "added in layer two" > l2/etc/ct-new
$ touch l2/etc/.wh.ct-old
$ for n in 1 2; do tar --sort=name --owner=0 --group=0 --numeric-owner --mtime=@0 -C l$n -cf layer$n.tar .; done
$ tar -tf layer2.tar
./
./etc/
./etc/.wh.ct-old
./etc/ct-new
```

The options of `tar` after `--sort=name` make the archive *reproducible*: the files are sorted by name, owned by root (`--owner=0 --group=0 --numeric-owner`) and carry a fixed timestamp (`--mtime=@0`). The same files then produce the same bytes and the same hash every time. That matters for a content-addressed store, and a runtime would want the files owned by root anyway.

## Blobs are named by their hash

To store a file as a blob you hash it and move it to `blobs/sha256/<hash>`. This tiny function does it, and prints the hash:

```bash
put() { d=$(sha256sum "$1" | cut -d' ' -f1); mv "$1" "blobs/sha256/$d"; echo "$d"; }
```

Order matters: **hash the final bytes, then move**. If you edit a file after you named it, its name is a lie, and every pointer to it is broken. Now build the config, the manifest and the index. `jq` builds the JSON, and `dpkg --print-architecture` gives the architecture name OCI uses (`arm64` or `amd64`, to match your Mac):

```console verify=output
$ cd ~/lessons/images-and-layers/demo
$ mkdir -p blobs/sha256
$ put() { d=$(sha256sum "$1" | cut -d' ' -f1); mv "$1" "blobs/sha256/$d"; echo "$d"; }
$ l1=$(put layer1.tar); l2=$(put layer2.tar)
$ s1=$(stat -c %s blobs/sha256/$l1); s2=$(stat -c %s blobs/sha256/$l2)
$ jq -n --arg arch "$(dpkg --print-architecture)" --arg d1 "sha256:$l1" --arg d2 "sha256:$l2" '{architecture: $arch, os: "linux", config: {Cmd: ["/bin/sh"]}, rootfs: {type: "layers", diff_ids: [$d1, $d2]}}' > config.json
$ c=$(put config.json); cs=$(stat -c %s blobs/sha256/$c)
$ jq -n --arg c "sha256:$c" --argjson cs $cs --arg d1 "sha256:$l1" --argjson s1 $s1 --arg d2 "sha256:$l2" --argjson s2 $s2 '{schemaVersion: 2, mediaType: "application/vnd.oci.image.manifest.v1+json", config: {mediaType: "application/vnd.oci.image.config.v1+json", digest: $c, size: $cs}, layers: [{mediaType: "application/vnd.oci.image.layer.v1.tar", digest: $d1, size: $s1}, {mediaType: "application/vnd.oci.image.layer.v1.tar", digest: $d2, size: $s2}]}' > manifest.json
$ m=$(put manifest.json); ms=$(stat -c %s blobs/sha256/$m)
$ jq -n --arg m "sha256:$m" --argjson ms $ms '{schemaVersion: 2, mediaType: "application/vnd.oci.image.index.v1+json", manifests: [{mediaType: "application/vnd.oci.image.manifest.v1+json", digest: $m, size: $ms, annotations: {"org.opencontainers.image.ref.name": "ct-demo"}}]}' > index.json
$ echo '{"imageLayoutVersion": "1.0.0"}' > oci-layout
$ find blobs oci-layout index.json -type f | sed 's/[0-9a-f]\{64\}/<sha256>/' | sort
blobs/sha256/<sha256>
blobs/sha256/<sha256>
blobs/sha256/<sha256>
blobs/sha256/<sha256>
index.json
oci-layout
```

(`--arg` passes a string and `--argjson` a number, so that `jq` writes `size` as a number and not as text. The annotation `org.opencontainers.image.ref.name` is the "tag": it's how Docker's `my-image:latest` names an entry of an index.) That's a complete OCI image: four blobs, an index and a marker, and nothing else.

## Following the chain

A tool reading the image does what you'd do by hand: start at `index.json`, follow each descriptor to a blob, and **verify** the blob before trusting it. The loop below checks that every blob really hashes to its name, and then follows index, manifest and config down to the layers, printing what it finds:

```console verify=output
$ cd ~/lessons/images-and-layers/demo
$ for f in blobs/sha256/*; do [ "$(sha256sum < $f | cut -d' ' -f1)" = "$(basename $f)" ] || echo "BAD $f"; done; echo "all blobs match their names"
all blobs match their names
$ m=$(jq -r '.manifests[0].digest' index.json); m=${m#sha256:}
$ jq -r '.mediaType' blobs/sha256/$m
application/vnd.oci.image.manifest.v1+json
$ c=$(jq -r '.config.digest' blobs/sha256/$m); c=${c#sha256:}
$ jq -r '.os, (.rootfs.diff_ids | length)' blobs/sha256/$c
linux
2
$ jq -r '.layers[].mediaType' blobs/sha256/$m
application/vnd.oci.image.layer.v1.tar
application/vnd.oci.image.layer.v1.tar
```

> [!NOTE]
> Almost every real layer is *compressed*: its media type is `application/vnd.oci.image.layer.v1.tar+gzip`, and the manifest's digest is the hash of the **compressed** file. The config's `diff_ids` always hold the hash of the **uncompressed** tar (`gzip -dc layer | sha256sum`). Docker uses the diff IDs to recognise a layer it already has, however it was compressed. Here the two hashes are equal because you didn't compress.

::exercise[oci-layout]

## From layers to a root filesystem: overlayfs

Now the question: how does a runtime turn these layers into the directory a container needs, without copying hundreds of megabytes for every container? It uses an **overlay filesystem** (overlayfs), a union mount in the kernel. You've seen one all along: it's the root of your own container. An overlay mount combines directories into one merged view:

- `lowerdir=A:B:C`: one or more **read-only** directories, topmost first (the image's layers, last layer first).
- `upperdir=U`: a **writable** directory, the container's own layer.
- `workdir=W`: an empty scratch directory on the same filesystem as `upperdir`.
- The mount point shows the union. For a path that exists in several, the topmost one wins.

Two things happen when the container changes the merged view, and both are the heart of why images work the way they do:

- **Copy-up.** To modify a file that lives in a lower layer, overlayfs first *copies the whole file* into `upperdir`, then lets the write happen there. The lower layer isn't touched, so the same layer can back a thousand containers.
- **Whiteouts.** To delete a file that lives in a lower layer, overlayfs creates a **whiteout** in `upperdir`: a *character device with device number 0/0*, with the file's name. It hides the lower file. (The OCI `.wh.` files are the same idea in tar form. An unpacker that targets overlayfs has to translate between them.)

The upper layer has to be a place where overlayfs can keep its bookkeeping: the kernel documentation says the upper filesystem must support extended attributes in the `trusted.*` or `user.*` namespace and must report valid `d_type` in directory listings. And the kernel's overlayfs code refuses outright to use a directory on another overlayfs as `upperdir` (the message in `fs/overlayfs/params.c` is `filesystem on ... not supported as upperdir`). Your home folder is a Docker *volume*, a directory on the VM's ext4 disk, and it works. Your container's own root (everything else, such as `/tmp`) is itself an overlay, so it doesn't. Try it, and you'll see the error you meet when a mount like this goes wrong:

```console verify=output exit=32
$ mkdir -p /tmp/ct-bad/{lower,upper,work,merged}
$ sudo mount -t overlay overlay -o lowerdir=/tmp/ct-bad/lower,upperdir=/tmp/ct-bad/upper,workdir=/tmp/ct-bad/work /tmp/ct-bad/merged
mount: /tmp/ct-bad/merged: wrong fs type, bad option, bad superblock on overlay, missing codepage or helper program, or other error.
       dmesg(1) may have more information after failed mount system call.
```

`mount` suggests `dmesg`, where the kernel would say what's wrong, but `dmesg` is closed to this container, so all you get is that generic message. (A `tmpfs` would work too, as would any filesystem that supports what overlayfs needs.) Remove the leftover folders, then, in your home folder, unpack the two layers into two directories, and make the other two that an overlay needs:

```console verify=output
$ rm -rf /tmp/ct-bad
$ ov=$HOME/lessons/images-and-layers/ov
$ mkdir -p $ov/lower1 $ov/lower2 $ov/upper $ov/work $ov/merged
$ cd ~/lessons/images-and-layers/demo
$ m=$(jq -r '.manifests[0].digest' index.json); m=${m#sha256:}
$ i=1; for d in $(jq -r '.layers[].digest' blobs/sha256/$m); do tar -xf blobs/sha256/${d#sha256:} -C $ov/lower$i; i=$((i + 1)); done
$ ls -A $ov/lower2/etc
.wh.ct-old
ct-new
```

You unpacked the two layers into `lower1` and `lower2`. Layer 2 still holds the OCI whiteout, `.wh.ct-old`, as a plain file. Overlayfs needs the other form, a character device `0/0` named `ct-old`. Translate it, then mount:

```console verify=output
$ ov=$HOME/lessons/images-and-layers/ov
$ sudo mknod $ov/lower2/etc/ct-old c 0 0 && rm $ov/lower2/etc/.wh.ct-old
$ sudo mount -t overlay overlay -o lowerdir=$ov/lower2:$ov/lower1,upperdir=$ov/upper,workdir=$ov/work $ov/merged
$ ls $ov/merged/etc
ct-hello
ct-new
```

`ct-old` exists in layer 1, but layer 2's whiteout hides it. `lowerdir=lower2:lower1` lists the *topmost* layer first, which is the reverse of the manifest's order. (Use absolute paths for all three directories: the kernel stores them as typed, and `findmnt` shows them as typed.)

Now be a container. Change a file that lives in a lower layer, and delete another one:

```console verify=output
$ ov=$HOME/lessons/images-and-layers/ov
$ echo "edited in the container" | tee -a $ov/merged/etc/ct-hello > /dev/null
$ cat $ov/merged/etc/ct-hello
hello from layer one
edited in the container
$ cat $ov/lower1/etc/ct-hello
hello from layer one
$ rm $ov/merged/etc/ct-new
$ ls $ov/upper/etc
ct-hello
ct-new
$ stat -c '%F' $ov/upper/etc/ct-hello
regular file
$ stat -c '%F, device %t:%T' $ov/upper/etc/ct-new
character special file, device 0:0
```

That is everything an overlay does:

- `ct-hello` was **copied up**: the upper layer has a full copy, with your change, and the lower layer still has the original.
- `ct-new` was **whited out**: it's still in `lower2`, and `upper/etc/ct-new` is a character device `0:0` that hides it.

Unmount the overlay. Throwing the upper layer away is also what `docker rm` does to a container: the writable layer goes, and the image layers stay.

```console verify=output
$ ov=$HOME/lessons/images-and-layers/ov
$ sudo umount $ov/merged
$ ls $ov/merged | wc -l
0
```

::exercise[overlay-copy-up]

## How Docker uses this

Everything above is what Docker's `overlay2` storage driver (and containerd's overlayfs snapshotter) does when it starts a container from an image:

1. Pull the layers, verify their digests, and unpack each one into a directory of its own. Whiteouts are converted. Layers that are already unpacked, from other images, are reused.
2. Create an empty `upperdir` and `workdir` for the new container.
3. Mount the overlay, with the image's layers as `lowerdir` and the new directories as `upperdir`/`workdir`. That mount is the container's root: you saw its options in the first lesson.
4. Add the image config's defaults (`Cmd`, `Env`, `WorkingDir`, ...) to the runtime configuration, and start the process, which is what the next lesson is about.

It's also why container filesystems behave as they do. Writing to a big file in a lower layer copies the whole file first, which is slow the first time. Deleting a file in a new layer doesn't make an image smaller, because the blob that contains it is still in the image. And data that matters belongs in a volume, because the upper layer disappears with the container.

## What you learned

- An OCI image layout is `oci-layout`, `index.json` and `blobs/sha256/<hash>`. The chain index, then manifest, then config and layers is held together by descriptors (`mediaType`, `digest`, `size`), and each blob is named by the SHA-256 of its content.
- A layer is a tar of changes. Deleting a file is a `.wh.<name>` entry. `config.rootfs.diff_ids` holds the hashes of the *uncompressed* layers, while the manifest's digests are of the blobs as stored.
- Hash the final bytes, then name the file. `tar --sort=name --owner=0 --group=0 --mtime=@0` makes a layer reproducible.
- An overlay mount combines read-only `lowerdir`s (topmost first) with a writable `upperdir` on a filesystem that supports extended attributes (your home volume does, your container's overlay root doesn't). Writing a lower file copies it up. Deleting one leaves a whiteout, a character device 0/0.
- A container's root is such a mount: the image's layers underneath, the container's own writable layer on top.
