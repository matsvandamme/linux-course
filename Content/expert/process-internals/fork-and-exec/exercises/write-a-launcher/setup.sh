set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace fork-and-exec

ws=$LEARNER_HOME/lessons/fork-and-exec

# The lesson's demo program: fork, exec, wait. Keep the learner's edits if it already exists.
if [ ! -e "$ws/forkdemo.c" ]; then
    cat > "$ws/forkdemo.c" <<'EOF'
#include <stdio.h>
#include <stdlib.h>
#include <sys/wait.h>
#include <unistd.h>

int main(void)
{
    pid_t pid = fork();              /* one process calls fork() ...           */
    if (pid == -1) {
        perror("fork");
        return 1;
    }
    if (pid == 0) {                  /* ... and two processes return from it   */
        char *argv[] = { "sh", "-c", "exit 3", NULL };
        execvp(argv[0], argv);       /* the child replaces its program         */
        perror("execvp");            /* only reached if the exec failed        */
        _exit(127);
    }

    int status;                      /* the parent waits for the child         */
    if (waitpid(pid, &status, 0) == -1) {
        perror("waitpid");
        return 1;
    }
    printf("raw wait status: 0x%04x\n", status);
    if (WIFEXITED(status))
        printf("child exited with status %d\n", WEXITSTATUS(status));
    else if (WIFSIGNALED(status))
        printf("child was killed by signal %d\n", WTERMSIG(status));
    return 0;
}
EOF
    chown "$LEARNER:$LEARNER" "$ws/forkdemo.c"
fi
