import std;

fn main() {
    var state: i32 = 1729;
    for i in 4194304 { state = ((i as i32) - state * 5) / 8; }
    print(state);
}
