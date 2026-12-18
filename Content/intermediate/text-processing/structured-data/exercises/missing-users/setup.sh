set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace structured-data
ws=$LEARNER_HOME/lessons/structured-data

# The exercise input: who should have logged in, and the (unsorted, repetitive) login list.
store=/var/lib/linuxcourse/text-processing
install -d -m 700 "$store"
if [ ! -s "$store/structured-expected.txt" ] || [ ! -s "$store/structured-logins.txt" ]; then
    pool=(amber basil cedric delia edwin fiona gareth helga isak juno klaus leona milan nadia otto petra)
    mapfile -t expected < <(printf '%s\n' "${pool[@]}" | shuf -n 11)
    printf '%s\n' "${expected[@]}" > "$store/structured-expected.txt"
    {
        # The first three log in (some twice); four to six of the other eight do too, so
        # at least two expected users are always missing.
        printf '%s\n' "${expected[@]:3}" | shuf -n $(( RANDOM % 3 + 4 ))
        printf '%s\n' "${expected[@]:0:3}" "${expected[@]:0:2}"
        printf '%s\n' quinn rosa   # contractors: logged in, but not expected
    } | shuf > "$store/structured-logins.txt"
    chmod 600 "$store/structured-expected.txt" "$store/structured-logins.txt"
fi
for f in expected logins; do
    if [ ! -f "$ws/$f.txt" ]; then
        install -m 644 -o learner -g learner "$store/structured-$f.txt" "$ws/$f.txt"
    fi
done
