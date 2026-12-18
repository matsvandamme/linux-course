set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace comparing-files
ws=$LEARNER_HOME/lessons/comparing-files

# A small website project, and a colleague's patch made with git-style a/ and b/ folders.
if [ ! -d "$ws/shop" ]; then
    tmp=$(mktemp -d)
    mkdir -p "$tmp/a/config" "$tmp/a/templates"
    printf '%s\n' '[shop]' 'currency = EUR' 'vat_rate = 21' 'free_shipping_from = 50' > "$tmp/a/config/settings.ini"
    printf '%s\n' '<footer>' '  <p>Shop opening hours: 9:00-17:00</p>' '  <p>Copyright 2025</p>' '</footer>' > "$tmp/a/templates/footer.html"
    cp -r "$tmp/a" "$tmp/b"
    printf '%s\n' '[shop]' 'currency = EUR' 'vat_rate = 21' 'free_shipping_from = 40' > "$tmp/b/config/settings.ini"
    printf '%s\n' '<footer>' '  <p>Shop opening hours: 9:00-18:00</p>' '  <p>Copyright 2026</p>' '</footer>' > "$tmp/b/templates/footer.html"
    # Fixed timestamps keep the patch headers the same on every setup.
    find "$tmp/a" -type f -exec touch -d '2026-06-02 09:00:00 UTC' {} +
    find "$tmp/b" -type f -exec touch -d '2026-06-02 09:15:00 UTC' {} +
    (cd "$tmp" && diff -ru a b > "$ws/colleague.patch") || true
    cp -r "$tmp/a" "$ws/shop"
    rm -rf "$tmp"
    chown -R learner:learner "$ws/shop" "$ws/colleague.patch"
fi
