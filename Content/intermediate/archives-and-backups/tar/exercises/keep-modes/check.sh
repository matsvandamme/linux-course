set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/tar
r=$ws/restored/release

if [ ! -d "$r" ]; then
    [ -d "$ws/release" ] && fail "You extracted into ~/lessons/tar itself. Extract into ~/lessons/tar/restored instead: tar has an option that changes directory first."
    fail "Nothing has been extracted into ~/lessons/tar/restored yet."
fi
for f in bin/deploy.sh shared/upload.txt config/app.conf; do
    [ -f "$r/$f" ] || fail "restored/release/$f is missing. Extract the whole archive."
done
d=$(stat -c %a "$r/bin/deploy.sh")
u=$(stat -c %a "$r/shared/upload.txt")
c=$(stat -c %a "$r/config/app.conf")
[ "$d $u $c" = "775 666 640" ] && pass "deploy.sh is 775, upload.txt 666 and app.conf 640, exactly as archived. Your umask didn't get a say."
if [ "$d" = 755 ] || [ "$u" = 644 ]; then
    fail "deploy.sh came out as $d and upload.txt as $u: your umask (0022) removed the group and other write bits. Remove restored/release and extract again with the option that keeps the archived permissions."
fi
fail "The modes are deploy.sh $d, upload.txt $u and app.conf $c, but the archive says 775, 666 and 640. Remove restored/release and extract again."
