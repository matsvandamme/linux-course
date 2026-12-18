set -euo pipefail
# 1. The package built in build-a-deb.
if dpkg-query -W pm-greet >/dev/null 2>&1; then
    dpkg --purge pm-greet >/dev/null 2>&1
fi
# 2. What "make install" put outside the package manager's view (any PREFIX the learner may have tried).
for prefix in /usr/local /usr; do
    for f in "$prefix/bin/rot13" "$prefix/share/man/man1/rot13.1"; do
        if [ -e "$f" ] && ! dpkg -S "$f" >/dev/null 2>&1; then rm -f "$f"; fi
    done
done
rmdir /usr/local/share/man/man1 2>/dev/null || true
rm -f /var/lib/linuxcourse/beyond-apt-build
