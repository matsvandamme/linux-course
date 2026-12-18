set -euo pipefail
# Undo the time-and-locale lesson: time zone back to Etc/UTC, no generated locales,
# the system locale back to the image's LANG=C.UTF-8.
timedatectl set-timezone Etc/UTC >/dev/null 2>&1 || ln -sfn /usr/share/zoneinfo/Etc/UTC /etc/localtime
echo Etc/UTC > /etc/timezone

# Comment out every locale that was selected in /etc/locale.gen (the image selects none),
# then remove the compiled locales; C.utf8 belongs to libc-bin and stays.
sed -i -E 's/^([^#[:space:]])/# \1/' /etc/locale.gen
rm -f /usr/lib/locale/locale-archive
for dir in /usr/lib/locale/*/; do
    [ -d "$dir" ] || continue
    [ "$(basename "$dir")" = C.utf8 ] && continue
    rm -rf -- "$dir"
done

printf 'LANG=C.UTF-8\n' > /etc/default/locale
