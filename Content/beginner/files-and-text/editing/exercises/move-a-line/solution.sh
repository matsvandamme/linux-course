set -euo pipefail
# The learner cuts line 3 with Control-K and pastes it with Control-U. Same move, with ex:
# delete line 3, then put it back after what is now line 4.
ex -s /home/learner/lessons/editing/make-tea.txt <<'ED'
3d
4put
wq
ED
