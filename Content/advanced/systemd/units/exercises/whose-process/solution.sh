set -euo pipefail
pid=$(pgrep -x sd-whisper | head -n 1)
unit=$(ps -o unit= -p "$pid" | tr -d ' ')
printf '%s\n' "$unit" > /home/learner/lessons/units/whisper.txt
