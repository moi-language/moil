# Typed ordering workload (#219)

Build Main.moi with -O2 and run without arguments for the dense signed
integer sorting workload. With one argument the workload instead searches
for missing and first-position integers in an unordered array. Expect
exit status 0 without output.

The two columns of sort.csv contain elapsed microseconds for the specialized
and generic stable paths, respectively. On macOS ARM64, four warmups and
30 alternating pairs gave a median ratio of 0.437 (95% CI 0.411–0.459).
Peak tracked memory fell from 107520 to 91104 bytes.

The compiler resolves the zero-argument Flow<int32>.sorted call to the
natural integer sorter. Only runtime values establish whether the range
is dense enough for counting. A histogram requires at least 32 items and
at most min(length, 4096) buckets. Sparse data falls back to stable sorting.
A caller-provided comparator always selects the generic stable path.

The integer search in search.csv uses the same measurement order with a
search argument. The median ratio was 0.816 (95% CI 0.769–0.847).
At a statically resolved LinearSearch<T>.indexOf call on integers or
booleans, four consecutive checks share one loop back edge. No sortedness
is inferred. Other types use ordinary equality in input order. Explicit
BinarySearch<T> continues to require input sorted by its comparator.
