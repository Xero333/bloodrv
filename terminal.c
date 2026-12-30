#include <poll.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <termios.h>
#include <unistd.h>
static struct termios saved;
static int active;
static volatile sig_atomic_t stop;
static void interrupt(int sig) {
    (void)sig;
    stop = 1;
}
void rv_end(void) {
    if (active)
        tcsetattr(0, TCSANOW, &saved);
    active = 0;
}
void rv_begin(void) {
    if (tcgetattr(0, &saved))
        return;
    struct termios t = saved;
    signal(SIGINT, interrupt);
    signal(SIGTERM, interrupt);
    signal(SIGHUP, interrupt);
    cfmakeraw(&t);
    active = 1;
    atexit(rv_end);
    tcsetattr(0, TCSANOW, &t);
}
int rv_input(void) {
    if (stop)
        return 29;
    struct pollfd fd = {.fd = 0, .events = POLLIN};
    unsigned char ch;
    if (poll(&fd, 1, 0) > 0 && read(0, &ch, 1) == 1)
        return ch;
    return -1;
}
void rv_output(unsigned char ch) {
    putchar(ch);
    fflush(stdout);
}
