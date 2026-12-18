set -euo pipefail
# Remove the libraries registered in this lesson (the exercise and the walkthrough) and rebuild the linker cache.
for f in /etc/ld.so.conf.d/*.conf; do
    [ -f "$f" ] || continue
    if grep -q '/opt/pm-banner' "$f"; then rm -f "$f"; fi
done
rm -rf /opt/pm-banner
rm -f /usr/local/lib/libpmbanner.so* /usr/lib/libpmbanner.so* /usr/local/lib/libgreet.so* \
      /usr/local/lib/libpmoracle.so* /usr/lib/libpmoracle.so*
ldconfig
rm -f /var/lib/linuxcourse/shared-libraries-token
