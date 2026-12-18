set -euo pipefail
# The keys the learner types: delete both adverts with dd, then cut the last line (G dd)
# and put it above the first line (gg P). Finally :wq.
vim -es -c 'normal! 2Gdd3GddGddggP' -c wq /home/learner/lessons/vim-essentials/playlist.txt
