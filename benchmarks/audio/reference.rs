fn main() {
    let mut samples = [0i32;128];
    for i in 0..128 { samples[i] = (i as i32) * 257 - 16384; }
    let (mut state, mut checksum) = (0, 0);
    for block in 0..32768 {
        let input = block % 113 - 56;
        for slot in &mut samples {
            let sample = *slot + input;
            state = (state * 3 + sample) / 4;
            *slot = sample - state;
        }
        checksum += samples[(block % 128) as usize] + state;
    }
    for i in 0..128 { checksum += samples[i] * ((i + 1) as i32); }
    println!("{}", checksum);
}
