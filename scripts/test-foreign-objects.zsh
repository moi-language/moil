#!/bin/zsh
set -eu
cd "${0:A:h:h}"
: ${MOIL:?supply a matching native compiler}
export MOIL_RUNTIME_ROOT="$PWD" MOIL_LIBRARY_ROOT="$PWD/bootstrap/library"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
echo 'root.package = bindings' > "$work/moislang.properties"
cat > "$work/counter.cpp" <<'CPP'
class Counter {
  int value;
public:
  explicit Counter(int start) : value(start) {}
  ~Counter() {}
  int add_value(int delta) { value += delta; return value; }
  int current_value() const { return value; }
  void reset_value() { value = 0; }
  int *cell() { return &value; }
  const int *view() const { return &value; }
  int *empty() { return nullptr; }
};
CPP
"${MOI_FOREIGN:-build/moi-foreign}" install cpp Counter "$work/counter.cpp" "$work"
cat > "$work/Main.moi" <<'MOI'
package bindings
import bindings.Counter
func main(): int {
    let count = Counter(40)
    defer { count.close() }
    if count.addValue(2) != 42 { return 1 }
    let cell = count.cell()
    if cell.isNull() || !cell.isValid() || cell.readOr(-1) != 42 { return 2 }
    if !cell.write(12) || count.currentValue() != 12 { return 3 }
    let read = count.view()
    if cell.isValid() || read.readOr(-1) != 12 { return 4 }
    count.resetValue()
    if read.isValid() || count.currentValue() != 0 { return 5 }
    if !count.empty().isNull() { return 6 }
    let old = count.cell()
    if !count.close() || count.close() || count.isOpen() { return 7 }
    let other = Counter(2)
    if old.write(7) || old.readOr(-1) != -1 || other.currentValue() != 2 { return 8 }
    other.close()
    return 0
}
MOI
"$MOIL" build "$work/Main.moi" --foreign-abi --emit-asm aarch64-apple-darwin -o "$work/app.s"
clang++ "$work/app.s" "$work/Counter_ffi.cpp.o" -o "$work/app"
MOIS_MEMORY_REPORT=1 "$work/app" 2>"$work/memory"
grep -q 'live blocks 0, live bytes 0' "$work/memory"
cat > "$work/Main.moi" <<'MOI'
package bindings
import bindings.Counter
func main(): int {
    let count = Counter(42)
    count.close()
    let invalid = count.cell()
    return invalid.readOr(1)
}
MOI
"$MOIL" build "$work/Main.moi" --foreign-abi --emit-asm aarch64-apple-darwin -o "$work/closed.s"
clang++ "$work/closed.s" "$work/Counter_ffi.cpp.o" -o "$work/closed"
rc=0
"$work/closed" >"$work/closed.log" 2>&1 || rc=$?
[[ $rc == 70 ]] || { cat "$work/closed.log"; exit 1; }
print 'PASS a closed owner cannot produce a null borrow'
cat > "$work/Main.moi" <<'MOI'
package bindings
import bindings.Counter
pulsar func illegal(owner: Counter): int { return owner.currentValue() }
func main(): int {
    let owner = Counter(1)
    illegal(owner)
    return 0
}
MOI
if "$MOIL" build "$work/Main.moi" --foreign-abi --emit-asm aarch64-apple-darwin -o "$work/bad.s" >"$work/errors"; then exit 1; fi
grep -q MOISL5003 "$work/errors" || { cat "$work/errors"; exit 1; }
print 'PASS C++ ownership, borrowed storage, invalidation, double close and Pulsar isolation'
