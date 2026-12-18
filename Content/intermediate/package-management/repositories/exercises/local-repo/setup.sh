set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace repositories
repo=/srv/pm-repo
# Keep an existing repository (setup must be idempotent).
[ -f "$repo/InRelease" ] && [ -f "$repo/pm-archive-keyring.gpg" ] && exit 0
rm -rf "$repo"
install -d "$repo"
build=$(mktemp -d)
export GNUPGHOME=$(mktemp -d)
trap 'rm -rf "$build" "$GNUPGHOME"' EXIT

# 1. A tiny package.
install -d "$build/pm-motd/DEBIAN" "$build/pm-motd/usr/bin"
cat > "$build/pm-motd/DEBIAN/control" <<'CONTROL'
Package: pm-motd
Version: 1.0
Architecture: all
Maintainer: Linux Course <course@example.invalid>
Section: misc
Priority: optional
Description: message of the day from the course repository
 Prints a short greeting, to show that apt installed it from
 the course's own signed repository.
CONTROL
printf '#!/bin/sh\necho "Hello from the course repository!"\n' > "$build/pm-motd/usr/bin/pm-motd"
chmod 755 "$build/pm-motd/usr/bin/pm-motd"
dpkg-deb --root-owner-group --build "$build/pm-motd" "$repo/pm-motd_1.0_all.deb" >/dev/null

# 2. A flat repository: the index, a Release file with its checksums, signed as InRelease.
cd "$repo"
dpkg-scanpackages --multiversion . /dev/null > Packages 2>/dev/null
gzip -9 -k -n Packages
{
    echo "Origin: Linux Course"
    echo "Label: Linux Course"
    echo "Suite: course"
    echo "Codename: course"
    echo "Date: $(date -Ru)"
    echo "SHA256:"
    for f in Packages Packages.gz; do
        printf ' %s %s %s\n' "$(sha256sum "$f" | cut -d' ' -f1)" "$(stat -c %s "$f")" "$f"
    done
} > Release
gpg --batch --quiet --pinentry-mode loopback --passphrase '' \
    --quick-gen-key 'Linux Course Repository <repo@course.invalid>' ed25519 sign never 2>/dev/null
gpg --batch --quiet --yes --clearsign -o InRelease Release 2>/dev/null
gpg --batch --quiet --export > pm-archive-keyring.gpg
chmod 644 ./*
