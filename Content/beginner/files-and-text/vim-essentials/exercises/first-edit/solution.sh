set -euo pipefail
# The same keys the learner types: G (last line), o (open a line below), the text; then :wq.
vim -es -c 'normal! Go- water the plants' -c wq /home/learner/lessons/vim-essentials/todo.txt
