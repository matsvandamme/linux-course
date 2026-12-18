set -euo pipefail
ws=/home/learner/lessons/grep
# -r searches the folder tree, -w accepts only "nut" as a whole word, -l prints file names.
file=$(grep -rlw nut "$ws/recipes")
[ -n "$file" ]
touch "$ws/allergy/$(basename "$file")"
