import std;

fn main() {
    var samples: i32[128] = [0; 128];
    for i in 128 { samples[i] = (i as i32) * 257 - 16384; }
    var state: i32 = 0;
    var checksum: i32 = 0;
    for frame in 32768 {
        let input = (frame % 113) as i32 - 56;
        for i in 128 {
            let sample = samples[i] + input;
            state = (state * 3 + sample) / 4;
            samples[i] = sample - state;
        }
        checksum += samples[frame % 128] + state;
    }
    for i in 128 { checksum += samples[i] * ((i as i32) + 1); }
    print(checksum);
}
