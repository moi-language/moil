#include <stdio.h>
int main(void) {
    int cells[128] = {0}, checksum = 0;
    for (int block = 0; block < 32768; ++block) {
        for (int i = 0; i < 128; ++i) cells[i] = (cells[i] * 3 + i + block) / 4;
        checksum += cells[block % 128];
    }
    for (int i = 0; i < 128; ++i) checksum += cells[i] * (i + 1);
    printf("%d\n", checksum);
}
