set -euo pipefail
cd /home/learner/lessons/elf-and-linking/static
gcc -o greeter greeter.c
gcc -static -o greeter-static greeter.c
