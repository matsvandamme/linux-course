set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
record=/var/lib/linuxcourse/si-priv-job
[ -f "$record" ] && [ -f /etc/cron.d/si-rotate ] || fail "The cron job isn't set up. Use Reset Lesson to create it."
getent passwd si-deploy >/dev/null || fail "The user si-deploy is missing. Use Reset Lesson to bring it back."
get() { awk -F= -v k="$1" '$1 == k { print $2 }' "$record"; }
sha() { sha256sum "$1" | awk '{ print $1 }'; }

[ "$(sha /etc/cron.d/si-rotate)" = "$(get cron_sha)" ] || fail "/etc/cron.d/si-rotate was changed. The job itself is fine: fix what it runs."
script=$(awk '$1 !~ /^#/ && $6 == "root" { print $7 }' /etc/cron.d/si-rotate | awk 'NR == 1')
[ -n "$script" ] && [ -f "$script" ] || fail "The script named in /etc/cron.d/si-rotate no longer exists. Keep the job working."
conf=$(awk '$1 == "source" || $1 == "." { print $2 }' "$script" | awk 'NR == 1')
[ -n "$conf" ] && [ -f "$conf" ] || fail "$script doesn't find its configuration file any more."
[ "$(sha "$script")" = "$(get script_sha)" ] || fail "The content of $script changed. Change who can write to it, not what it does."
[ "$(sha "$conf")" = "$(get conf_sha)" ] || fail "The content of $conf changed. Change who can write to it, not what it says."
[ -x "$script" ] || fail "$script isn't executable, so the job would fail."

# Everything root runs or reads, and every directory on the way, must belong to root
# and must not be writable by anybody else.
audit() {
    local p=$1 owner u
    while :; do
        owner=$(stat -c %U "$p")
        if [ "$owner" != "root" ]; then fail "$p belongs to $owner. The owner of a file can change it, and root runs this job."; fi
        for u in learner si-deploy; do
            if runuser -u "$u" -- test -w "$p"; then fail "$u can write to $p, and root runs the job that depends on it."; fi
        done
        [ "$p" = "/" ] && break
        p=$(dirname "$p")
    done
}
audit "$script"
audit "$conf"

out=$("$script" 2>&1) || fail "$script doesn't run any more: $(printf '%s' "$out" | head -n 1)"
[ -f /var/log/si-app/last-rotation ] || fail "The script ran but didn't write its log."
pass "Only root can change the script, what it sources, or the directories around them. A cron job that runs as root is only as safe as the weakest file in its path."
