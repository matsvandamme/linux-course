set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace manipulating-files

b=$LEARNER_HOME/lessons/manipulating-files/build
# Keep an existing build folder (setup must be idempotent).
[ -d "$b" ] && exit 0

mkdir -p "$b/cache"
for _ in $(seq $(( RANDOM % 4 + 3 ))); do
    touch "$b/obj-$(( RANDOM % 900 + 100 )).tmp"
done
touch "$b/link.tmp"
for _ in $(seq $(( RANDOM % 3 + 2 ))); do
    touch "$b/cache/chunk-$(( RANDOM % 900 + 100 )).tmp"
done
printf 'int main(void) { return 0; }\n' > "$b/main.c"
printf 'all:\n\tcc -o app main.c\n' > "$b/Makefile"
printf 'Remember: the .tmp files are safe to delete.\n' > "$b/notes.tmp.txt"
printf '1. Build\n2. Clean up\n' > "$b/tmp-plan.md"
printf 'Header: {{title}}\n' > "$b/page.tmpl"
chown -R learner:learner "$b"
