# Checksums, signatures and GPG

How do you know a file is the one you meant to have: that a download wasn't corrupted, a configuration wasn't quietly edited, a release really came from its author? Two tools answer two different questions. A **hash** answers "has this changed?", and a **signature** answers "who vouches for this?". In this lesson you'll use both: record a baseline with `sha256sum`, catch tampering against it, and sign and verify a file with GnuPG.

## Hashes: a fingerprint of the content

A cryptographic hash function turns any amount of data into a short, fixed-size value. SHA-256 produces 256 bits, shown as 64 hexadecimal digits:

```console verify=output
$ printf 'hello\n' | sha256sum
5891b5b522d5df086d0ff0b110fbd9d21bb4fc7163af34d08286a2e846f6be03  -
```

The `-` stands for standard input. The useful properties: the same input always gives the same hash, the slightest change gives a completely different one, and nobody can feasibly construct a different file with a given hash. Avoid `md5sum` and `sha1sum` for security: practical collisions exist for both.

A hash alone proves nothing about *who* made the file. If an attacker can replace a download, they can replace the checksum next to it too. Hashes protect integrity only when the hash itself comes from somewhere trustworthy.

## Manifests and sha256sum -c

Give `sha256sum` several files and it prints one line each: the hash, two spaces and the path. Saved to a file, that list is a **manifest** (or *baseline*), and `-c` checks the files against it later:

```console verify=output exit=1
$ cd "$(mktemp -d)"
$ printf 'port = 22\n' > a.conf
$ printf 'debug = false\n' > b.conf
$ sha256sum a.conf b.conf > SUMS
$ sha256sum -c SUMS
a.conf: OK
b.conf: OK
$ printf 'debug = true\n' > b.conf
$ sha256sum -c --quiet SUMS
b.conf: FAILED
sha256sum: WARNING: 1 computed checksum did NOT match
```

- `-c` reads the manifest and prints `OK` or `FAILED` per file. It exits 1 if anything failed or couldn't be read, so scripts can rely on it.
- `--quiet` prints only the failures; `--ignore-missing` skips files that no longer exist instead of reporting them.
- Paths are stored as you typed them, so run `-c` from the same directory you created the manifest in. Relative paths make a manifest portable.

To record a whole directory tree, let `find` hand every file to `sha256sum`. `-exec … {} +` passes many files per call:

```bash
cd ~/lessons/integrity
find site -type f -exec sha256sum {} + > site.sha256
```

This is the core of host intrusion detection tools such as AIDE: record a baseline of important files while the system is known to be good, store it where an attacker can't change it (offline, or on another machine), and compare regularly.

::exercise[make-baseline]

## What a manifest can't tell you

`sha256sum -c` checks only the files the manifest **lists**. A file someone *added* afterwards is invisible to it: no line, no check, no warning. So an integrity check has two halves:

1. **Changed files:** `sha256sum -c` finds them.
2. **New files:** compare the list of files that exist with the list of files the manifest knows. Watch out for hidden files, whose names start with a dot: plain `ls` doesn't show them, but `ls -a` and `find` do.

```bash
cd ~/lessons/integrity/release
find . -type f ! -name SHA256SUMS -printf '%P\n' | sort > /tmp/present
awk '{ print $2 }' SHA256SUMS | sort > /tmp/listed
comm -23 /tmp/present /tmp/listed
```

`find -printf '%P\n'` prints each path relative to the starting point, `awk` takes the path column of the manifest, and `comm -23` prints the lines only found in the first sorted list: the files the manifest never heard of.

When you find a tampered file on a real system, don't delete it. It's evidence of what the attacker did; move it aside where it can't run.

::exercise[spot-tampering]

## Signatures: who vouches for this?

A **digital signature** combines a hash with public-key cryptography. The author hashes the file and encrypts that hash with their **private key**; anyone with the matching **public key** can check that the signature fits the file. A valid signature proves two things: the file hasn't changed since signing, and it was signed by whoever holds that private key.

On Linux the standard tool is **GnuPG** (`gpg`), an implementation of OpenPGP. It's how Ubuntu signs its package lists: apt verifies them against the keys named by `Signed-By:` in `/etc/apt/sources.list.d/ubuntu.sources`.

### A key for practice

GnuPG keeps keys in a home directory, `~/.gnupg` by default. The `GNUPGHOME` variable points it elsewhere, which keeps a practice key away from any real ones. This lesson prepared `~/lessons/integrity/gnupg` (mode 700, because gpg warns about unsafe permissions):

```bash
export GNUPGHOME=~/lessons/integrity/gnupg
gpg --batch --passphrase '' --quick-generate-key 'Sec Release <release@linuxcourse.test>' ed25519 sign never
```

- `--quick-generate-key USER-ID ALGO USAGE EXPIRE` makes a key in one line: an Ed25519 key, usable for signing, which never expires. Real keys should expire (for example `2y`) and be extended while in use.
- `--batch --passphrase ''` skips the passphrase prompt. That's acceptable only for a throwaway key; a real private key deserves a passphrase.

For scripted key generation, GnuPG also reads a parameter file with `gpg --batch --gen-key params.txt`, containing lines such as `Key-Type: EDDSA`, `Key-Curve: ed25519`, `Name-Email: …`, `Expire-Date: 1y`, `%no-protection` and `%commit`. `gpg --list-keys` (or `-k`) shows your public keys, `gpg --list-secret-keys` (or `-K`) the private ones.

### Sign, export, verify

A **detached signature** is a separate file, so the original stays untouched; that's how software releases are usually signed:

```bash
cd ~/lessons/integrity
gpg --detach-sign --output announce.txt.sig announce.txt
gpg --armor --export release@linuxcourse.test > release-key.asc
gpg --verify announce.txt.sig announce.txt
```

- `--detach-sign` writes a binary signature; add `--armor` for a text version (conventionally `.asc`).
- `--export` writes the **public** key, and `--armor` makes it pasteable text that begins with `-----BEGIN PGP PUBLIC KEY BLOCK-----`. Never hand out the output of `--export-secret-keys`.
- `--verify SIG FILE` reports `Good signature from "Sec Release <release@linuxcourse.test>"` with exit status 0, or `BAD signature` with exit status 1 if the file changed.

Always give `--verify` both the signature and the file. With only the signature, gpg guesses the data file from the name, and it's easy to end up checking something other than what you think.

::exercise[sign-release]

## The trust question

When someone else imports your public key and verifies, gpg says `Good signature`, followed by a warning:

```text
gpg: Good signature from "Sec Release <release@linuxcourse.test>" [unknown]
gpg: WARNING: The key's User ID is not certified with a trusted signature!
gpg:          There is no indication that the signature belongs to the owner.
```

The mathematics only proves that *this key* signed the file. Whether the key really belongs to the person named in it is a separate question, because anyone can create a key with any name. OpenPGP answers it with the **web of trust**: you check a key's **fingerprint** (`gpg --fingerprint`) through a separate channel, such as in person, on the project's HTTPS website or over the phone, and then **certify** it with your own key (`gpg --sign-key`). Keys you created yourself show `[ultimate]` trust. Package managers sidestep the question by shipping trusted keys with the system, which is why `Signed-By:` points at a keyring file.

## What you learned

- A hash (`sha256sum`) detects changes; a signature (`gpg`) also says who vouches for the content.
- `sha256sum -c` checks files against a manifest, but only the files it lists: look for new and hidden files separately.
- `gpg --quick-generate-key`, `--detach-sign`, `--armor --export` and `--verify SIG FILE` cover signing a release.
- A good signature proves which key signed. Verify the key's fingerprint out of band before you trust it.
