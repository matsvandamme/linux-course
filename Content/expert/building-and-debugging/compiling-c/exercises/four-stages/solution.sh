set -euo pipefail
cd /home/learner/lessons/compiling-c/app
gcc -E app.c -o app.i
gcc -S app.c -o app.s
gcc -c app.c -o app.o
gcc app.o -o app
