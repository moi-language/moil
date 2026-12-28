# Signed array widths in typed CFG (#234)

Exploratory Darwin 25.5.0 arm64 measurements against cf6057d with Apple
Clang 21.0.0. CPU model and virtualization were unavailable. The compiler
was built with scripts/build-native-benchmark-compiler.sh. Successive
self-hosted assembly files matched. Both compiler binaries are 9107688
bytes. Tagged storage and the bytecode format are unchanged.

Each CSV row contains candidate and reference wall time in microseconds
including process launch. Each series discards four warmup pairs and
alternates order starting with the candidate. The parity checker uses
10000 paired resamples with the second column repeated as all three
references. The results file uses c_* for the reference, including the
control compiler. The measurements ran from the worktree root
after preparing build/control, build/verified and build/check-O{2,3}
with the native C benchmark script in --check mode. The pilot uses
100 pairs. The follow-up uses 1000 pairs for compile.csv. Python subprocess.check_output
and time.monotonic_ns bracket each launch. Output checks are outside the
timer. The compiler receives the source and a fresh .mlbc path.

The pilot interval was 0.946257–1.045465. The follow-up ratio was
1.013885 [1.003930, 1.020682]. This is within the provisional 3% budget
but shows a small slowdown on this input. Investigate before merging.
Physical layout changes and tag removal remain out of scope for this step.

For compilation the input is TypedCfgArrayWidths.moi. Each compiler
must reproduce its own bytecode on every invocation. The bytecode differs
between routes. Both VMs return 42. Mixed widths stay on the general path.
For execution each file has 100 pairs against C. The scalar, array and
audio checksums are 322638, 809917188 and 4211. Control and candidate
produce byte-identical assembly for all six cases. This does not establish
performance for other programs, bootstrap latency, peak RSS or Linux.

## Rejected single-pass variant

The follow-up removed the counting walk by looking up the preceding
result operation during lowering. It reached a fixed point and produced
identical bytecode and native assembly to the first version for both
new valid fixtures across the five Darwin optimization levels. The
benchmark assembly also remained identical at -O2 and -O3.

The reference for each row below is cf6057d. The long input uses an
int32 array initialized with 0 through 127 and returns element 42.
Both versions produced bytecode identical to the control for this input.

| Candidate | CSV | Pairs | Compile ratio | 95% interval |
|---|---|---:|---:|---:|
| Single pass on TypedCfgArrayWidths | single.csv | 1000 | 1.009750 | 0.999904–1.018232 |
| Single pass on long input | single-long.csv | 300 | 1.016408 | 1.008998–1.028357 |
| Original change on long input | original-long.csv | 300 | 0.996952 | 0.984374–1.009785 |

Keep the original implementation for review. The single-pass variant
regressed the established int32 path. The int64 fixture cost still needs
investigation before integration. These are separate runs against the
same control, not a paired comparison between the two variants.

The rejected change against 8544fed8 is preserved for reproduction.

```diff
diff --git a/bootstrap/src/ir/TypedIr.moi b/bootstrap/src/ir/TypedIr.moi
index 112adab..00af073 100644
--- a/bootstrap/src/ir/TypedIr.moi
+++ b/bootstrap/src/ir/TypedIr.moi
@@ -663,15 +663,18 @@ func cfgValueType(bg: CompilerState, ty: int32): bool { return cfgScalarType(ty)

 func cfgLowerArrayItems(src: int32[], bg: CompilerState, env: CfgBuildEnv, block: int32, head: int32): int32 {
     if head < 0 { return 0 }
-    let previous = cfgLowerArrayItems(src, bg, env, block, bg.nc[head])
+    let before = cfgLowerArrayItems(src, bg, env, block, bg.nc[head])
     if env.failed != 0 { return 0 }
+    // Each successful expression leaves its result operation last. Save
+    // the previous index before nested expressions append their own ops.
+    let previous = bg.cfg_ops.len() - 1
     let ty = cfgLowerExpr(src, bg, env, block, bg.nb[head])
-    // Mixed widths need contextual conversion on the general path.
-    if (ty != -7 && ty != signed64Code()) || (previous != 0 && ty != previous) {
+    if (ty != -7 && ty != signed64Code()) ||
+       (before > 0 && cfgOpType(bg.cfg_ops[previous]) != ty) {
         env.failed = 1
         return 0
     }
-    return ty
+    return before + 1
 }

 func cfgArgumentCount(bg: CompilerState, head: int32): int32 {
@@ -772,11 +775,9 @@ func cfgLowerExpr(src: int32[], bg: CompilerState, env: CfgBuildEnv, block: int3
     if kind == syntaxKindId(SyntaxKind.Field) { return cfgFieldAccess(src, bg, env, block, nd, 0) }
     if kind == syntaxKindId(SyntaxKind.ObjectLiteral) { return cfgNewObject(src, bg, env, block, nd) }
     if kind == syntaxKindId(SyntaxKind.ArrayLiteral) {
-        let itemType = cfgLowerArrayItems(src, bg, env, block, bg.nc[nd])
-        if env.failed != 0 { return 0 }
-        let count = cfgArgumentCount(bg, bg.nc[nd])
-        if count == 0 { env.failed = 1; return 0 }
-        let arrayType = arrayOf(itemType)
+        let count = cfgLowerArrayItems(src, bg, env, block, bg.nc[nd])
+        if env.failed != 0 || count == 0 { env.failed = 1; return 0 }
+        let arrayType = arrayOf(cfgOpType(bg.cfg_ops[bg.cfg_ops.len() - 1]))
         cfgAddOp(bg, block, CfgOperation.Array, count, arrayType, bg.na[nd])
         return arrayType
     }
```

## Hoist invariant verifier IDs and dispatch common operations first

The previous 1.39% cost was not reproduced after these changes.
The same pair protocol and control were used. The 300-pair long run
was inconclusive at the 3% compile budget, so it is retained separately.

| File | Input | Pairs | Median ratio | Paired 95% interval |
|---|---|---:|---:|---:|
| fastshort.csv | TypedCfgArrayWidths | 1000 | 0.987375 | 0.968286–1.002730 |
| fastlong.csv | 128 integers | 300 | 0.980777 | 0.915494–1.030860 |
| fastrepeat.csv | 128 integers | 1000 | 0.948626 | 0.932042–0.969123 |

The compiler converged. Both fixtures retained identical bytecode
relative to the first implementation. The six measured benchmark
assemblies remain byte-identical to cf6057d. Host contention was
variable, so compare within runs only.
