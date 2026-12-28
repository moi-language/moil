# ARM64 array experiment for #231

Keep the existing emitter. The candidate did not establish non-regression
against the previous compiler or parity with C. This is exploratory data
from Darwin 25.5.0 arm64, Apple Clang 21.0.0, -O2, 4194304 iterations.
CPU model and virtualization were unavailable. RSS and compile time were
not measured. No Linux result is implied.

| File | Reference | Candidate/reference | Paired 95% interval |
|---|---|---:|---:|
| baseline.csv | 4b7488b | 1.023225 | 0.973370–1.081698 |
| c.csv | C | 1.866783 | 1.742438–2.003240 |

Each file is a separate run following the [protocol](../../native-c.md).
Columns are candidate and reference elapsed microseconds including launch.
Four warmup pairs were discarded, then 100 pairs alternated starting with
the candidate. Every execution produced 809917188. Use the parity checker
with column two repeated to supply all three reference columns as in
scripts/benchmark-native-c.zsh. Ratios use medians and 10000 paired resamples.

To reproduce the candidate, apply the following diff to 4b7488b in an
isolated checkout, rebuild to a fixed point and emit aarch64-apple-darwin
assembly. Four LD2 instructions use a scratch cursor. Four ST2 instructions
advance the live cursor only after group validation. The eight tagged
cells still occupy 128 bytes. The diff is experimental and inactive.

```diff
diff --git a/bootstrap/src/backend/native/NativeLoop.moi b/bootstrap/src/backend/native/NativeLoop.moi
index 5735064..ad602c4 100644
--- a/bootstrap/src/backend/native/NativeLoop.moi
+++ b/bootstrap/src/backend/native/NativeLoop.moi
@@ -194,7 +194,7 @@ class NativeLoop {
     }

     // Vectorize a[i] = f(a[i], i, invariant scalars) in groups of eight.
-    // Unzip paired loads into 64-bit payloads and tags. No pointer or local is
+    // Split interleaved loads into 64-bit payloads and tags. No pointer or local is
     // committed until every tag in the group is known to be an integer.
     // Untouched groups and the tail rejoin the checked scalar loop.
     private method vectorStores(image: NativeImage, output: NativeAssembly, emit: NativeLoopEmitter, body: int32, stop: int32, fast: string): void {
@@ -226,7 +226,7 @@ class NativeLoop {
             emit.storePair(output, cursor, n)
             n = n + 1
         }
-        emit.finishGroup(output, fast, cursor)
+        emit.finishGroup(output, fast)
     }

     public method attempt(image: NativeImage, output: NativeAssembly, fn: int32, base: int32, offset: int32, length: int32): void {
diff --git a/bootstrap/src/backend/native/NativeLoopEmitter.moi b/bootstrap/src/backend/native/NativeLoopEmitter.moi
index 855b3c4..c842636 100644
--- a/bootstrap/src/backend/native/NativeLoopEmitter.moi
+++ b/bootstrap/src/backend/native/NativeLoopEmitter.moi
@@ -117,12 +117,12 @@ class NativeLoopEmitter {

     public method checkedGroup(out: NativeAssembly, fast: string, cursor: int32): void {
         out.label(fast + "_vector")
+        // Keep the live cursor at the first unchecked cell until all tags pass.
+        out.line("mov x11, " + scalar(out, cursor))
         var n = 0
         while n < 4 {
             let tagName = vector(out, 2 * n + 1)
-            out.line("ldp q30, q31, [" + scalar(out, cursor) + ", #" + out.decimal(n * 32) + "]")
-            out.line("uzp1 " + vector(out, 2 * n) + ", v30.2d, v31.2d")
-            out.line("uzp2 " + tagName + ", v30.2d, v31.2d")
+            out.line("ld2 {" + vector(out, 2 * n) + ", " + tagName + "}, [x11], #32")
             if n == 0 { out.line("cmeq v26.2d, " + tagName + ", v27.2d") }
             else {
                 out.line("cmeq v29.2d, " + tagName + ", v27.2d")
@@ -138,14 +138,10 @@ class NativeLoopEmitter {
     public method storePair(out: NativeAssembly, cursor: int32, index: int32): void {
         out.line("add v16.2d, v16.2d, v17.2d")
         let pair = vector(out, 2 * index) + ", " + vector(out, 2 * index + 1)
-        out.line("zip1 v30.2d, " + pair)
-        out.line("zip2 v31.2d, " + pair)
-        out.line("stp q30, q31, [" + scalar(out, cursor) + ", #" + out.decimal(32 * index) + "]")
+        out.line("st2 {" + pair + "}, [" + scalar(out, cursor) + "], #32")
     }

-    public method finishGroup(out: NativeAssembly, fast: string, index: int32): void {
-        let cursor = scalar(out, index)
-        out.line("add " + cursor + ", " + cursor + ", #128")
+    public method finishGroup(out: NativeAssembly, fast: string): void {
         out.line("add x0, x0, #8")
         out.line("sub x9, x8, x0")
         out.line("cmp x9, #8")
```
