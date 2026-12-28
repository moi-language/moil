// POSIX boundary for timing one process. The checker and workloads stay in Moi.
#define _POSIX_C_SOURCE 200809L
#include <errno.h>
#include <fcntl.h>
#include <spawn.h>
#include <stdio.h>
#include <sys/wait.h>
#include <time.h>
#include <unistd.h>

extern char **environ;

int main(int argc, char **argv) {
    // elapsed EXECUTABLE OUTPUT [ARG ...]. Preserve argv's final NULL.
    if (argc < 3) return 2;
    char *output = argv[2];
    char **args = argv + 2;
    args[0] = argv[1];
    posix_spawn_file_actions_t actions;
    struct timespec start, end;
    pid_t pid;
    int status;
    if (posix_spawn_file_actions_init(&actions) ||
        posix_spawn_file_actions_addopen(&actions, STDOUT_FILENO, output,
                                         O_CREAT | O_TRUNC | O_WRONLY, 0600) ||
        clock_gettime(CLOCK_MONOTONIC, &start) ||
        posix_spawn(&pid, argv[1], &actions, NULL, args, environ)) return 2;
    while (waitpid(pid, &status, 0) < 0) {
        if (errno != EINTR) return 2;
    }
    if (clock_gettime(CLOCK_MONOTONIC, &end) ||
        !WIFEXITED(status) || WEXITSTATUS(status) != 0) return 2;
    posix_spawn_file_actions_destroy(&actions);
    long long ns = (end.tv_sec - start.tv_sec) * 1000000000LL + end.tv_nsec - start.tv_nsec;
    if (ns < 500 || ns > 9999999000LL) return 2;
    printf("%lld\n", (ns + 500) / 1000);
    return 0;
}
