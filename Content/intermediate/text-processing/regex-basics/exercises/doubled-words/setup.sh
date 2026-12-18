set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace regex-basics
ws=$LEARNER_HOME/lessons/regex-basics

# The exercise input: a draft with some doubled words, some look-alikes and clean lines.
store=/var/lib/linuxcourse/text-processing
orig=$store/regex-basics-draft.txt
install -d -m 700 "$store"
if [ ! -s "$orig" ]; then
    doubled=(
        'we went to to the market'
        'the report is is nearly finished'
        'please check the the backup first'
        'it was a very very long night'
        'save the file and and close it'
        'the server was down down for an hour'
        'she said that that was enough'
        'run the tests again again tomorrow'
    )
    lookalikes=(
        'this is the final version'
        'that hat belongs to the driver'
        'an analysis of the logs'
        'the theory holds for now'
        'in innovative ways'
        'his history of edits is long'
    )
    clean=(
        'the build finished without errors'
        'remember to rotate the logs'
        'nobody reads the manual twice'
        'grep prints the matching lines'
        'the disk is almost full'
        'restart the service after the update'
        'copy the config before editing it'
        'ask before deleting anything'
    )
    {
        printf '%s\n' "${doubled[@]}" | shuf -n 4
        printf '%s\n' "${lookalikes[@]}" | shuf -n 4
        printf '%s\n' "${clean[@]}" | shuf -n 5
    } | shuf > "$orig"
    chmod 600 "$orig"
fi
if [ ! -f "$ws/draft.txt" ]; then
    install -m 644 -o learner -g learner "$orig" "$ws/draft.txt"
fi
