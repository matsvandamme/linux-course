set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace chown-and-sudo

site=$LEARNER_HOME/lessons/chown-and-sudo/site
[ -d "$site" ] && exit 0   # keep the learner's work if setup runs again
mkdir -p "$site/css"
echo '<h1>Hello from nginx</h1>' > "$site/index.html"
echo '<h1>Contact</h1>' > "$site/contact.html"
echo 'h1 { color: teal; }' > "$site/css/style.css"
chown -R learner:learner "$site"
chmod -R u=rwX,g=rX,o= "$site"
