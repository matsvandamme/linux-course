set -euo pipefail
cd /home/learner/lessons/integrity/release
# Files whose checksum no longer matches...
sha256sum -c --quiet SHA256SUMS 2>/dev/null | awk -F': ' '/FAILED$/ { print $1 }' > /tmp/sec-bad.$$ || true
# ...and files the manifest doesn't list at all (sha256sum -c can't notice those).
find . -type f ! -name SHA256SUMS -printf '%P\n' | sort > /tmp/sec-all.$$
awk '{ print $2 }' SHA256SUMS | sort > /tmp/sec-listed.$$
comm -23 /tmp/sec-all.$$ /tmp/sec-listed.$$ >> /tmp/sec-bad.$$
while IFS= read -r f; do mv -- "$f" ../quarantine/; done < /tmp/sec-bad.$$
rm -f /tmp/sec-bad.$$ /tmp/sec-all.$$ /tmp/sec-listed.$$
