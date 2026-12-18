set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace lsm
ws=/home/learner/lessons/lsm
record=/var/lib/linuxcourse/si-lsm-context
install -d -m 700 /var/lib/linuxcourse
if [ -f "$record" ] && [ -f "$ws/contexts.txt" ]; then exit 0; fi

procs=(
  "system_u:system_r:httpd_t:s0|httpd"
  "system_u:system_r:sshd_t:s0-s0:c0.c1023|sshd"
  "system_u:system_r:crond_t:s0-s0:c0.c1023|crond"
  "unconfined_u:unconfined_r:unconfined_t:s0-s0:c0.c1023|bash"
)
files=(
  "system_u:object_r:httpd_sys_content_t:s0|/var/www/html/index.html"
  "unconfined_u:object_r:user_home_t:s0|/home/ana/report.txt"
  "system_u:object_r:var_log_t:s0|/var/log/messages"
  "system_u:object_r:shadow_t:s0|/etc/shadow"
)
p=${procs[$(( RANDOM % 4 ))]}
f=${files[$(( RANDOM % 4 ))]}
pctx=${p%%|*}; pcmd=${p##*|}
fctx=${f%%|*}; fpath=${f##*|}
pid=$(( 300 + RANDOM % 9000 ))

cat > "$ws/contexts.txt" <<TXT
# Output from an SELinux system (this kernel has no SELinux). ps -eZ shows the
# security context of a process, ls -Z the context of a file.

\$ ps -eZ | grep $pcmd
$pctx $pid ? 00:00:01 $pcmd

\$ ls -Z $fpath
$fctx $fpath
TXT
chown learner:learner "$ws/contexts.txt"
IFS=: read -r u r t l <<<"$pctx"
ft=$(printf '%s' "$fctx" | cut -d: -f3)
l=${pctx#*:*:*:}
printf 'user=%s\nrole=%s\ntype=%s\nlevel=%s\nfile-type=%s\n' "$u" "$r" "$t" "$l" "$ft" > "$record"
chmod 600 "$record"
