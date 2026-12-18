set -euo pipefail
cd /home/learner/lessons/file-transfer
printf -- '-mkdir reports\nput report.txt reports/\nls -l reports\n' > upload.sftp
sftp -b upload.sftp peer >/dev/null
