import std;

fn main() {
    var cells: i32[128] = [0; 128];
    var checksum: i32 = 0;
    for frame in 32768 {
        for i in 128 { cells[i] = (cells[i] * 3 + (i as i32) + (frame as i32)) / 4; }
        checksum += cells[frame % 128];
    }
    for i in 128 { checksum += cells[i] * ((i as i32) + 1); }
    print(checksum);
}
