set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace grep
ws=$LEARNER_HOME/lessons/grep

# A recipe collection. Many recipes contain the letters "nut" inside other words;
# exactly one, chosen at random, lists the allergen "nut" as a word of its own.
if [ ! -d "$ws/recipes" ]; then
    mkdir -p "$ws/recipes/cakes" "$ws/recipes/mains" "$ws/recipes/drinks"
    names=(cakes/carrot-cake cakes/banana-bread cakes/lemon-drizzle cakes/chocolate-brownies
           mains/vegetable-curry mains/pumpkin-soup mains/fish-pie mains/mushroom-risotto
           drinks/hot-chocolate drinks/mango-smoothie)
    notes=("Grate some nutmeg over the top." "Sprinkle with desiccated coconut." "Serve with a doughnut on the side."
           "Contains peanuts." "Rich in nutrients." "Season with salt and pepper." "Garnish with fresh herbs."
           "Best eaten warm." "Keeps for three days in the fridge." "Use coconut milk for a dairy-free version.")
    chosen=$(( RANDOM % ${#names[@]} ))
    for i in "${!names[@]}"; do
        f=$ws/recipes/${names[$i]}.txt
        title=${names[$i]#*/}
        {
            echo "Recipe: ${title//-/ }"
            echo "Serves: $(( RANDOM % 6 + 2 ))"
            echo "Method: mix, cook and enjoy."
            echo "Note: ${notes[$i]}"
            if [ "$i" -eq "$chosen" ]; then
                echo "Allergy advice: may contain traces of nut."
            fi
        } > "$f"
    done
fi
install -d "$ws/allergy"
chown -R learner:learner "$ws/recipes" "$ws/allergy"
