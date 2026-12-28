fn main() {
    let mut state = 1729i32;
    for i in 0..4194304 { state = (i - state * 5) / 8; }
    println!("{}", state);
}
