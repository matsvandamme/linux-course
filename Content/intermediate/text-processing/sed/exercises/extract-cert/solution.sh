set -euo pipefail
cd /home/learner/lessons/sed
sed -n '/^-----BEGIN CERTIFICATE-----$/,/^-----END CERTIFICATE-----$/p' bundle.txt > cert.pem
