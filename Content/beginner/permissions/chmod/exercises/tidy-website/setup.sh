set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace chmod

site=$LEARNER_HOME/lessons/chmod/website
[ -d "$site" ] && exit 0   # keep the learner's work if setup runs again
mkdir -p "$site/css" "$site/images" "$site/blog/2026"
echo '<h1>Welcome</h1>' > "$site/index.html"
echo '<h1>About me</h1>' > "$site/about.html"
echo 'body { font-family: sans-serif; }' > "$site/css/style.css"
echo 'A picture of a penguin, in words.' > "$site/images/penguin.txt"
echo '<h1>My first post</h1>' > "$site/blog/2026/first-post.html"
chown -R learner:learner "$site"
# A messy mix: private directories, and files that are too closed or too open.
find "$site" -type d -exec chmod 700 {} +
chmod 600 "$site/index.html" "$site/css/style.css"
chmod 640 "$site/about.html"
chmod 666 "$site/images/penguin.txt"
chmod 400 "$site/blog/2026/first-post.html"
