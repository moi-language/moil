fn main() {
    let mut cells = [0i32; 128];
    let mut checksum = 0;
    for block in 0..32768 {
        for (i, cell) in cells.iter_mut().enumerate() {
            *cell = (*cell * 3 + i as i32 + block) / 4;
        }
        checksum += cells[(block % 128) as usize];
    }
    for i in 0..128 { checksum += cells[i] * (i as i32 + 1); }
    println!("{}", checksum);
}
