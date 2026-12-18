set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/io
brief=$ws/requirements.txt
job=$ws/job.fio

[ -f "$brief" ] || fail "The brief is missing. Use Reset Lesson to create it."
[ -f "$job" ] || fail "There's no ~/lessons/io/job.fio yet. Read ~/lessons/io/requirements.txt and write the job file."

want() { awk -v k="$1" '{ for (i = 1; i <= NF; i++) if (index($i, k "=") == 1) { v = substr($i, length(k) + 2); sub(/[^a-z0-9].*/, "", v); print v; exit } }' "$brief"; }
rw=$(want rw); bs=$(want bs); depth=$(want iodepth)
size=$(want size); size=${size%m}
runtime=$(want runtime)

# fio accepts the file syntactically?
if ! runuser -u "$LEARNER" -- fio --parse-only "$job" >/dev/null 2>&1; then
    fail "fio can't parse job.fio. Run: fio --parse-only ~/lessons/io/job.fio to see what it complains about."
fi

scratch=$(mktemp -d)
chown "$LEARNER:$LEARNER" "$scratch"
cleanup() { rm -rf "$scratch"; }
trap cleanup EXIT
if ! ( cd "$ws" && timeout 90 runuser -u "$LEARNER" -- fio --output-format=json --output="$scratch/out.json" "$job" >/dev/null 2>"$scratch/err.txt" ); then
    fail "fio parsed job.fio but the run failed or took too long. Try it yourself: fio ~/lessons/io/job.fio"
fi

msg=$(python3 - "$scratch/out.json" "$rw" "$bs" "$depth" "$size" "$runtime" <<'PY'
import json, re, sys
path, rw, bs, depth, size_mb, runtime = sys.argv[1:7]
with open(path) as f:
    out = json.load(f)
jobs = out.get("jobs", [])
if not jobs:
    print("the job file defines no job")
    sys.exit()
glob = out.get("global options", {})

def to_bytes(text):
    m = re.fullmatch(r"(\d+)\s*([kmgt]?)i?b?", text.strip().lower())
    if not m:
        return None
    return int(m.group(1)) * {"": 1, "k": 1024, "m": 1024**2, "g": 1024**3, "t": 1024**4}[m.group(2)]

problems = []
for job in jobs:
    opts = dict(glob)
    opts.update(job.get("job options", {}))
    name = job.get("jobname", "?")
    if opts.get("rw", opts.get("readwrite")) != rw:
        problems.append("rw is not %s in job %s" % (rw, name))
    if to_bytes(opts.get("bs", "4k")) != to_bytes(bs):
        problems.append("bs is not %s in job %s" % (bs, name))
    if opts.get("iodepth") != depth:
        problems.append("iodepth is not %s in job %s" % (depth, name))
    if opts.get("ioengine") != "libaio":
        problems.append("ioengine is not libaio in job %s" % name)
    if str(opts.get("direct", "0")).lower() not in ("1", "true", "yes", "on"):
        problems.append("direct is not 1 in job %s" % name)
    size = to_bytes(opts.get("size", "0"))
    if size != int(size_mb) * 1024 * 1024:
        problems.append("size is not %sm in job %s" % (size_mb, name))
    if opts.get("runtime") not in (runtime, runtime + "s"):
        problems.append("runtime is not %s seconds in job %s" % (runtime, name))
    if job.get("error", 0) != 0:
        problems.append("job %s reported an error" % name)
    if job["read"]["total_ios"] + job["write"]["total_ios"] == 0:
        problems.append("job %s did no I/O" % name)
print("; ".join(problems))
PY
)
[ -z "$msg" ] || fail "The job runs, but it doesn't match the brief: $msg."
pass "The job parses, runs and matches the brief. With libaio and direct=1, iodepth really keeps that many requests in flight."
