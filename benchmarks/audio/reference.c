#include <stdio.h>
int main(void) {
    int samples[128];
    for (int i = 0; i < 128; ++i) samples[i] = i * 257 - 16384;
    int state = 0, checksum = 0;
    for (int block = 0; block < 32768; ++block) {
        int input = block % 113 - 56;
        for (int i = 0; i < 128; ++i) {
            int sample = samples[i] + input;
            state = (state * 3 + sample) / 4;
            samples[i] = sample - state;
        }
        checksum += samples[block % 128] + state;
    }
    for (int i = 0; i < 128; ++i) checksum += samples[i] * (i + 1);
    printf("%d\n", checksum);
}
