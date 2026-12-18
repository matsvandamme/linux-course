set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/comparing-files
shop=$ws/shop

[ -d "$shop" ] || fail "The shop folder is missing. Use Reset Lesson to bring it back."
settings_new='[shop]
currency = EUR
vat_rate = 21
free_shipping_from = 40'
footer_new='<footer>
  <p>Shop opening hours: 9:00-18:00</p>
  <p>Copyright 2026</p>
</footer>'
s_ok=0; f_ok=0
[ "$(cat "$shop/config/settings.ini" 2>/dev/null)" = "$settings_new" ] && s_ok=1
[ "$(cat "$shop/templates/footer.html" 2>/dev/null)" = "$footer_new" ] && f_ok=1

if [ $s_ok -eq 1 ] && [ $f_ok -eq 1 ]; then
    rej=$(find "$ws" -name '*.rej' -printf '%P\n' 2>/dev/null | head -n 1)
    [ -n "$rej" ] && pass "Both files are patched. A leftover $rej from an earlier try can be deleted."
    pass "Both files are patched. -p1 stripped the a/ and b/ that git-style patches put in front of every path."
fi
[ -d "$shop/a" ] || [ -d "$shop/b" ] && fail "patch created a or b folders inside shop. Remove them with rm -r, and use -p1 so patch strips that first folder from the paths."
[ -e "$shop/settings.ini" ] || [ -e "$shop/footer.html" ] && fail "There's a settings.ini or footer.html directly in shop: the paths were stripped too far. Remove it and use -p1."
[ $s_ok -eq 1 ] && fail "settings.ini is patched, but footer.html isn't yet."
[ $f_ok -eq 1 ] && fail "footer.html is patched, but settings.ini isn't yet."
fail "Neither file in shop is patched yet. From inside the shop folder, apply ../colleague.patch with patch -p1."
