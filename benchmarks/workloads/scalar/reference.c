#include <stdio.h>
int main(void) {
    int state = 1729;
    for (int i = 0; i < 4194304; ++i) state = (i - state * 5) / 8;
    printf("%d\n", state);
}
