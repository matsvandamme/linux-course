set -euo pipefail
cd /home/learner/lessons/sed
sed -i.bak \
    -e 's/^debug = true$/debug = false/' \
    -e 's/^#pool_size/pool_size/' \
    -e '/^\[server\]$/,/^$/s/^port = .*/port = 9090/' \
    app.conf
