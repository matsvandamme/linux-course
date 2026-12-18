set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace command-lists
ws=$LEARNER_HOME/lessons/command-lists

# site/: a tiny website to archive.
install -d -o learner -g learner "$ws/site" "$ws/site/css"
printf '<h1>Hello</h1>\n' > "$ws/site/index.html"
printf '<h1>About</h1>\n' > "$ws/site/about.html"
printf 'h1 { color: teal; }\n' > "$ws/site/css/style.css"
chown learner:learner "$ws/site/index.html" "$ws/site/about.html" "$ws/site/css/style.css"
