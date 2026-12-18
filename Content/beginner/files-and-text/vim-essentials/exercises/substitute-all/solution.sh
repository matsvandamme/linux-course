set -euo pipefail
# Exactly the command the learner types in vim, then :wq.
vim -es -c '%s/shopdb_old/shopdb/g' -c wq /home/learner/lessons/vim-essentials/database.conf
