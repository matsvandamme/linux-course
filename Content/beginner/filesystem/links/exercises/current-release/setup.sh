set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace links

app=$LEARNER_HOME/lessons/links/app
record=/var/lib/linuxcourse/links-current-release

# Keep an existing set of releases (setup must be idempotent); build a fresh one otherwise.
if [ -f "$record" ] && [ -d "$app/releases/$(cat "$record")" ]; then
    exit 0
fi
rm -rf -- "$app"
mkdir -p "$app/releases"

# Four releases on distinct random days of 2025, named so that they sort by date.
days=()
while [ ${#days[@]} -lt 4 ]; do
    d=$(( RANDOM % 365 ))
    case " ${days[*]} " in *" $d "*) continue ;; esac
    days+=("$d")
done
for d in "${days[@]}"; do
    name=release-$(date -u -d "2025-01-01 + $d days" +%F)
    mkdir -p "$app/releases/$name"
    printf '%s\n' "$name" > "$app/releases/$name/VERSION"
done
chown -R learner:learner "$app"

newest=$(ls "$app/releases" | sort | tail -n 1)
install -d -m 700 /var/lib/linuxcourse
printf '%s\n' "$newest" > "$record"
chmod 600 "$record"
