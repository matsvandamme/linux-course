set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace sed
ws=$LEARNER_HOME/lessons/sed

# The exercise input: a small INI-style config. Ports are random, so the edit must use
# patterns rather than the exact old values.
store=/var/lib/linuxcourse/text-processing
orig=$store/sed-app.conf
install -d -m 700 "$store"
if [ ! -s "$orig" ]; then
    cat > "$orig" <<CONF
# app.conf - settings for the demo service
[server]
host = 0.0.0.0
port = $(( RANDOM % 900 + 8000 ))
debug = true

[database]
host = db.internal
port = $(( RANDOM % 900 + 5400 ))
#pool_size = 10
debug = true

[cache]
ttl = $(( RANDOM % 50 * 60 + 60 ))
CONF
    chmod 600 "$orig"
fi
if [ ! -f "$ws/app.conf" ]; then
    install -m 644 -o learner -g learner "$orig" "$ws/app.conf"
    rm -f "$ws/app.conf.bak"
fi
