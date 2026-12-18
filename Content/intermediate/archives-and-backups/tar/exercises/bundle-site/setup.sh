set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace tar
s=$LEARNER_HOME/lessons/tar/site

mkdir -p "$s/css" "$s/js" "$s/img" "$s/logs" "$s/cache"
printf '<h1>Welcome</h1>\n' > "$s/index.html"
printf '<h1>About us</h1>\n' > "$s/about.html"
printf 'body { font-family: sans-serif; }\n' > "$s/css/style.css"
printf 'console.log("menu");\n' > "$s/js/menu.js"
printf '<svg xmlns="http://www.w3.org/2000/svg"/>\n' > "$s/img/logo.svg"
printf 'GET /index.html 200\n' > "$s/logs/access.log"
printf 'no errors\n' > "$s/logs/error.log"
printf 'debug: menu loaded\n' > "$s/debug.log"
printf '<h1>Welcome</h1> (cached)\n' > "$s/cache/index.html"
printf '<h1>About us</h1> (cached)\n' > "$s/cache/about.html"
chown -R learner:learner "$s"
