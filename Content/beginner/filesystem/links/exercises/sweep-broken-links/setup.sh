set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace links

ws=$LEARNER_HOME/lessons/links
record=/var/lib/linuxcourse/links-sweep-broken-links

# Keep an existing folder (setup must be idempotent); build a fresh one otherwise.
if [ -f "$record" ] && [ -d "$ws/shortcuts" ] && [ -d "$ws/library" ]; then
    exit 0
fi
rm -rf -- "$ws/shortcuts" "$ws/library"
mkdir -p "$ws/shortcuts" "$ws/library"

names=(budget holidays recipes reading-list garden contacts playlist)
# Pick three distinct names whose targets will be missing.
broken=()
while [ ${#broken[@]} -lt 3 ]; do
    n=${names[$(( RANDOM % ${#names[@]} ))]}
    case " ${broken[*]} " in *" $n "*) continue ;; esac
    broken+=("$n")
done

install -d -m 700 /var/lib/linuxcourse
: > "$record.new"
i=0
for n in "${names[@]}"; do
    case " ${broken[*]} " in
        *" $n "*)
            # Broken: alternate between a missing file in library/ and a vanished absolute path.
            if [ $(( i % 2 )) -eq 0 ]; then
                ln -s "../library/$n-old.txt" "$ws/shortcuts/$n"
            else
                ln -s "/home/learner/old-laptop/$n.txt" "$ws/shortcuts/$n"
            fi
            printf 'broken %s\n' "$n" >> "$record.new"
            ;;
        *)
            printf '%s\n' "My $n" > "$ws/library/$n.txt"
            ln -s "../library/$n.txt" "$ws/shortcuts/$n"
            printf 'ok %s\n' "$n" >> "$record.new"
            ;;
    esac
    i=$(( i + 1 ))
done
chown -hR learner:learner "$ws/shortcuts" "$ws/library"

mv "$record.new" "$record"
chmod 600 "$record"
