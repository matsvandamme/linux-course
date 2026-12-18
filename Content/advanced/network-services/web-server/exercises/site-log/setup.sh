set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace web-server
ws=$LEARNER_HOME/lessons/web-server

# The small site and manual the learner publishes with nginx. Each page carries a random
# code, so the checks can tell the learner's copy from anything else on the system.
# Existing files are kept: setup must be idempotent and mustn't undo the learner's work.
code() { printf '%04x%04x' $((RANDOM % 65536)) $((RANDOM % 65536)); }

if [ ! -f "$ws/site/index.html" ]; then
    install -d -o learner -g learner "$ws/site"
    cat > "$ws/site/index.html" <<EOF
<!doctype html>
<html>
<head><title>Lab site</title></head>
<body>
<h1>Welcome to the lab site</h1>
<p>Site code: site-$(code)</p>
<p><a href="/about.html">About</a> | <a href="/manual/">Manual</a></p>
</body>
</html>
EOF
    cat > "$ws/site/about.html" <<'EOF'
<!doctype html>
<html>
<head><title>About the lab site</title></head>
<body><p>This site is served by nginx from /var/www/ns-site.</p></body>
</html>
EOF
    chown learner:learner "$ws/site/index.html" "$ws/site/about.html"
fi

if [ ! -f "$ws/manual/guide.html" ]; then
    install -d -o learner -g learner "$ws/manual"
    cat > "$ws/manual/index.html" <<EOF
<!doctype html>
<html>
<head><title>Lab manual</title></head>
<body><h1>Lab manual</h1><p><a href="guide.html">Read the guide</a></p></body>
</html>
EOF
    cat > "$ws/manual/guide.html" <<EOF
<!doctype html>
<html>
<head><title>Lab guide</title></head>
<body><p>Guide code: guide-$(code)</p></body>
</html>
EOF
    chown learner:learner "$ws/manual/index.html" "$ws/manual/guide.html"
fi
