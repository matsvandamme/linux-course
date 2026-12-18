set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace integrity
site=$LEARNER_HOME/lessons/integrity/site
[ -d "$site" ] && exit 0
install -d -o learner -g learner "$site" "$site/css" "$site/config"
printf '<!doctype html>\n<h1>Welcome</h1>\n' > "$site/index.html"
printf '<!doctype html>\n<h1>About us</h1>\n' > "$site/about.html"
printf 'body { font-family: sans-serif; }\n' > "$site/css/style.css"
printf 'listen = 8080\ndebug = false\nadmin_ip = 10.0.0.5\n' > "$site/config/app.conf"
chown -R learner:learner "$site"
