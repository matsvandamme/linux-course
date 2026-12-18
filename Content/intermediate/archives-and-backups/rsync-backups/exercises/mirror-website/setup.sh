set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace rsync-backups
ws=$LEARNER_HOME/lessons/rsync-backups

# Material for the lesson's examples (rewritten on every run, so always the same).
mkdir -p "$ws/demo/docs/guides"
printf 'Read me first.\n' > "$ws/demo/docs/readme.txt"
printf 'Step 1.\n' > "$ws/demo/docs/guides/install.txt"
printf 'Use it.\n' > "$ws/demo/docs/guides/usage.txt"
chown -R learner:learner "$ws/demo"

# The live website and last month's mirror. Built only once, so a rerun never undoes your work.
if [ ! -d "$ws/website" ]; then
    # The live website, with fixed timestamps.
    w=$ws/website
    mkdir -p "$w/css" "$w/img"
    printf '<h1>Welcome, spring edition</h1>\n' > "$w/index.html"
    printf '<h1>About us</h1>\n' > "$w/about.html"
    printf 'body { color: #222; }\n' > "$w/css/site.css"
    printf '<svg xmlns="http://www.w3.org/2000/svg"/>\n' > "$w/img/logo.svg"
    find "$w" -type f -exec touch -d '2026-03-01 09:00' {} +

    # Last month's mirror: an outdated page and a page the site no longer has.
    m=$ws/mirror
    rm -rf -- "$m"
    mkdir -p "$m/css"
    printf '<h1>Welcome, winter edition</h1>\n' > "$m/index.html"
    printf '<h1>About us</h1>\n' > "$m/about.html"
    printf 'body { color: #222; }\n' > "$m/css/site.css"
    printf '<h1>Winter sale!</h1>\n' > "$m/winter-sale.html"
    find "$m" -type f -exec touch -d '2026-02-01 09:00' {} +
    chown -R learner:learner "$w" "$m"
fi
