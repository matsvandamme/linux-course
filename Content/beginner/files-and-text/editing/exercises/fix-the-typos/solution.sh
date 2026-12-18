set -euo pipefail
# The learner edits in nano; the reference solution makes the same three fixes with sed.
sed -i -e 's/^Shoping /Shopping /' -e 's/^- tomatos$/- tomatoes/' -e 's/^- cofee$/- coffee/' \
    /home/learner/lessons/editing/shopping.txt
