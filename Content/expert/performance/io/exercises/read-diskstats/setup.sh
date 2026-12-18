set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace io

ws=$LEARNER_HOME/lessons/io
before=$ws/diskstats-before.txt
after=$ws/diskstats-after.txt
# Keep existing snapshots (setup must be idempotent).
if [ -f "$before" ] && [ -f "$after" ]; then
    exit 0
fi

# Ten seconds apart. Choose round numbers so that the answers are whole numbers.
wiops=$(( 5 + RANDOM % 90 )); wiops=$(( wiops * 10 ))      # writes per second
wkib=$(( 10 + RANDOM % 190 )); wkib=$(( wkib * 100 ))      # KiB written per second
await=$(( 2 + RANDOM % 38 ))                                # ms per write
util=$(( 5 + RANDOM % 90 ))                                 # percent
riops=$(( RANDOM % 50 )); rkib=$(( riops * 8 ))

dw=$(( wiops * 10 )); dsec_w=$(( wkib * 2 * 10 )); dms_w=$(( await * dw ))
dr=$(( riops * 10 )); dsec_r=$(( rkib * 2 * 10 )); dms_r=$(( dr * 2 ))
dio_ms=$(( util * 100 ))
dweighted=$(( dms_w + dms_r ))

emit() {   # snapshot index (0 = before, 1 = after)
    local k=$1 name=vdz
    local r=$(( 1000000 + RANDOM )) rs=$(( 40000000 + RANDOM * 100 )) rms=$(( 300000 + RANDOM ))
    local w=$(( 5000000 + RANDOM * 3 )) ws_=$(( 900000000 + RANDOM * 1000 )) wms=$(( 50000000 + RANDOM * 10 ))
    local io=$(( 20000000 + RANDOM * 5 )) wt=$(( 80000000 + RANDOM * 5 ))
    if [ "$k" = 1 ]; then
        r=$(( r_base + dr )); rs=$(( rs_base + dsec_r )); rms=$(( rms_base + dms_r ))
        w=$(( w_base + dw )); ws_=$(( ws_base + dsec_w )); wms=$(( wms_base + dms_w ))
        io=$(( io_base + dio_ms )); wt=$(( wt_base + dweighted ))
    else
        r_base=$r; rs_base=$rs; rms_base=$rms; w_base=$w; ws_base=$ws_; wms_base=$wms; io_base=$io; wt_base=$wt
    fi
    printf ' 254       0 vda %d 120 8000000 90000 %d 900 30000000 700000 0 400000 800000 0 0 0 0 0 0\n' $(( 700000 + k * 1234 )) $(( 4000000 + k * 3210 ))
    printf ' 254      16 %s %d 0 %d %d %d 0 %d %d 0 %d %d 0 0 0 0 0 0\n' "$name" "$r" "$rs" "$rms" "$w" "$ws_" "$wms" "$io" "$wt"
    printf '   7       0 loop0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0\n'
}
emit 0 > "$before"
emit 1 > "$after"
chown "$LEARNER:$LEARNER" "$before" "$after"
