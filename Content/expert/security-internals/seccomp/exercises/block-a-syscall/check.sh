set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/seccomp/filter
record=/var/lib/linuxcourse/si-seccomp-task
[ -f "$record" ] && [ -f "$ws/filter.c" ] || fail "The filter exercise isn't set up. Use Reset Lesson to create it."
read -r call err num < "$record"

# Build the learner's filter.c against the trusted harness, in a scratch directory.
tmp=$(mktemp -d)
chmod 755 "$tmp"
cp "$ws/filter.c" "$tmp/filter.c"
cp /opt/si-seccomp/main.c "$tmp/main.c"
chmod 644 "$tmp/filter.c" "$tmp/main.c"
if ! gcc -w -o "$tmp/sandbox" "$tmp/main.c" "$tmp/filter.c" >/dev/null 2>&1; then
    rm -rf "$tmp"
    fail "filter.c doesn't compile. Run gcc -Wall -o sandbox main.c filter.c in ~/lessons/seccomp/filter and read the first error."
fi
chmod 755 "$tmp/sandbox"
out=$(cd "$tmp" && timeout 10 runuser -u learner -- "$tmp/sandbox" 2>&1)
status=$?
rm -rf "$tmp"
if [ $status -ne 0 ]; then
    fail "The program didn't finish normally (status $status). A filter that kills the process or returns an error early is not what we want. Output: $(printf '%s' "$out" | head -n 1)"
fi

filters=$(printf '%s\n' "$out" | awk '$1 == "filters" { print $2 }')
[ "${filters:-0}" -ge 2 ] 2>/dev/null || fail "No extra seccomp filter is active in the program. install_filter() has to install one with prctl(PR_SET_SECCOMP, SECCOMP_MODE_FILTER, ...)."

got=$(printf '%s\n' "$out" | awk -v c="$call" '$1 == c { print $2 }')
if [ "$got" != "$num" ]; then
    if [ "$got" = "0" ]; then fail "$call still works. Does your filter compare the system call number with SYS_$call and return SECCOMP_RET_ERRNO?"; fi
    fail "$call fails with errno $got, but the task asks for $err (errno $num)."
fi
others=$(printf '%s\n' "$out" | awk -v c="$call" 'NF == 2 && $1 != "filters" && $1 != c && $2 != 0 { print $1 }' | head -n 1)
[ -z "$others" ] || fail "$others fails too. Only $call may be refused; everything else must be allowed."
pass "$call now fails with $err and nothing else changed. The kernel runs your small BPF program on every system call, before the call itself."
