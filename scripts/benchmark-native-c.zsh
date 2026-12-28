#!/bin/zsh
# Emit on a self-hosting build machine. Assemble, link and time on target.
set -eu
setopt pipefail
trap 'print -u2 "native C benchmark build or execution failed"; exit 2' ZERR
export LC_ALL=C
root=${MOIL_BENCHMARK_ROOT:-${0:A:h:h}}
die() { print -ru2 -- "$*"; exit 2; }
hashInput() {
    if (( $+commands[sha256sum] )); then sha256sum | awk '{ print $1 }'
    else shasum -a 256 | awk '{ print $1 }'
    fi
}
digest() {
    local value
    value=$(hashInput < "$1")
    [[ ${#value} == 64 ]] || die "SHA-256 unavailable"
    print -r -- "$value"
}
sourceState() {
    local who=$1
    if git rev-parse --verify HEAD >/dev/null 2>&1; then
        print "${who}_revision=$(git rev-parse HEAD)"
        if [[ -n $(git status --porcelain --untracked-files=normal) ]]; then print "${who}_tree=dirty"
        else print "${who}_tree=clean"
        fi
    else print "${who}_revision=unknown ${who}_tree=unknown"
    fi
}
typeset -A fixtures references checks
fixtures=(scalar benchmarks/workloads/scalar/Main.moi array benchmarks/workloads/array/Main.moi audio bootstrap/fixtures/projects/audioBlock/Main.moi)
references=(scalar benchmarks/workloads/scalar/reference.c array benchmarks/workloads/array/reference.c audio benchmarks/audio/reference.c)
checks=(scalar 322638 array 809917188 audio 4211)
cases=(scalar array audio)
manifest() {
    local input
    for input in target.txt level.txt producer.txt check.s scalar.s array.s audio.s; do
        print "$(digest "$bundle/$input")  $input"
    done
    for input in benchmarks/parity/Main.moi "$fixtures[audio]" "$fixtures[array]" "$fixtures[scalar]" "$references[audio]" "$references[array]" "$references[scalar]"; do
        print "$(digest "$input")  $input"
    done
}
emit() {
    local scenario
    [[ -x $MOIL ]] || die 'MOIL must name a native compiler executable'
    case $target in
        aarch64-apple-darwin|aarch64-unknown-linux-gnu|x86_64-unknown-linux-gnu) ;;
        *) die "unsupported target $target" ;;
    esac
    export MOIL_RUNTIME_ROOT="$root" MOIL_LIBRARY_ROOT="$root/bootstrap/library"
    mkdir -p "$bundle"
    print -r -- "$target" > "$bundle/target.txt"
    level=${OPT:--O3}
    [[ $level == -O[0123s] ]] || die "expected OPT=-O0, -O1, -O2, -O3 or -Os"
    local -a flags
    flags=("$level")
    if ! grep -q 'textBytes("-O2")' bootstrap/src/project/ProjectCommand.moi; then
        case $level in
            -O0) flags=(--opt debug) ;;
            -O1|-O2) flags=(--opt balanced) ;;
            -O3) flags=(--opt speed) ;;
            -Os) flags=(--opt size) ;;
        esac
    fi
    print -r -- "$level" > "$bundle/level.txt"
    {
        sourceState producer
        print "moi_flags=$flags"
        print "producer_host=$(uname -smr)"
        print "compiler_sha256=$(digest "$MOIL")"
        print "moi=$level checker=default target=$target"
    } > "$bundle/producer.txt"
    "$MOIL" build benchmarks/parity/Main.moi --emit-asm "$target" -o "$bundle/check.s"
    for scenario in $cases; do
        "$MOIL" build "$fixtures[$scenario]" "${flags[@]}" --emit-asm "$target" -o "$bundle/$scenario.s"
    done
    manifest > "$bundle/manifest.sha256"
    print "emitted $target"
}
hostTarget() {
    case $(uname -sm) in
        'Darwin arm64') print aarch64-apple-darwin ;;
        'Linux aarch64'|'Linux arm64') print aarch64-unknown-linux-gnu ;;
        'Linux x86_64') print x86_64-unknown-linux-gnu ;;
        *) die "unsupported host $(uname -sm)" ;;
    esac
}
identifyHost() {
    local cpu virt translated
    if [[ $target == aarch64-apple-darwin ]]; then
        cpu=$(sysctl -n machdep.cpu.brand_string 2>/dev/null || print unknown)
        virt=$(sysctl -n kern.hv_vmm_present 2>/dev/null || print unknown)
        translated=$(sysctl -n sysctl.proc_translated 2>/dev/null || print unknown)
        [[ $translated != 1 ]] || die 'translated execution cannot qualify'
        print "translated=$translated"
    else
        cpu=$(awk -F ': ' '/^(model name|Hardware|CPU part)[[:space:]]*:/ {print $2;exit}' /proc/cpuinfo)
        [[ -n $cpu ]] || cpu=unknown
        if [[ $mode == --run ]]; then
            if [[ $target == x86_64-unknown-linux-gnu ]]; then
                grep -q '^vendor_id' /proc/cpuinfo || die 'x86-64 processor identity mismatch'
            else
                grep -q '^CPU architecture' /proc/cpuinfo || die 'ARM processor identity mismatch'
            fi
        fi
        virt=unknown
        if (( $+commands[systemd-detect-virt] )); then
            virt=$(systemd-detect-virt 2>/dev/null || true)
        fi
        if [[ $mode == --run && ( $cpu == *QEMU* || $virt == qemu || -n ${QEMU_CPU:-} || -n ${QEMU_LD_PREFIX:-} ) ]]; then
            die 'use --check for emulation'
        fi
    fi
    print "cpu=$cpu"
    print "virtualization=${virt:-unknown}"
}
assemble() {
    local src=$1 binary=$2
    if [[ $target == aarch64-apple-darwin ]]; then
        as -arch arm64 "$src" -o "$binary.o"
        ld -arch arm64 -platform_version macos "$sdk" "$sdk" -syslibroot "$sdkRoot" -lSystem -e _main "$binary.o" -o "$binary"
    else
        as "$src" -o "$binary.o"
        ld -static -e _start "$binary.o" -o "$binary"
    fi
}
usage='usage: benchmark-native-c.zsh --emit TARGET DIR | --run DIR | --check DIR'
mode=${1:-}
case $mode in
    --emit)
        (( $# == 3 )) || die "$usage"
        target=$2
        bundle=${3:a}
        : ${MOIL:?set MOIL to a native compiler executable}
        MOIL=${MOIL:a}
        cd "$root"
        emit
        exit 0 ;;
    --run|--check)
        (( $# == 2 )) || die "$usage"
        bundle=${2:a} ;;
    *) die "$usage" ;;
esac
runs=${RUNS:-60}
[[ $runs == <30-1000> ]] || die 'RUNS must be 30..1000'
cc=${CC:-cc}
target=$(hostTarget)
cd "$root"
[[ -f $bundle/target.txt && $(<"$bundle/target.txt") == $target ]] || die "expected assembly for $target"
manifest | cmp - "$bundle/manifest.sha256" || die 'assembly or workload changed'
level=$(<"$bundle/level.txt")
[[ $level == -O[0123s] ]] || die "invalid optimization level"
out=${OUT:-$root/build/native-c/$target/$level}
out=${out:a}
mkdir -p "$out"
[[ $out != $bundle ]] || die 'use a separate output directory'
if [[ $target == aarch64-apple-darwin ]]; then
    sdk=$(xcrun --show-sdk-version)
    sdkRoot=$(xcrun --show-sdk-path)
fi
{
    cat "$bundle/producer.txt"
    print "runner_host=$(uname -smr)"
    sourceState runner
    identifyHost
    "$cc" --version | sed -n '1p'
    print "manifest_sha256=$(digest "$bundle/manifest.sha256")"
    print "mode=$mode cc=$cc c=$level iterations=4194304 rss=unmeasured"
    if [[ $mode == --run ]]; then print "runs=$runs warmups=4 columns_us=moi,c"; fi
} > "$out/metadata.txt"
assemble "$bundle/check.s" "$out/check"
print "check_sha256=$(digest "$out/check")" >> "$out/metadata.txt"
scripts/test-parity.zsh "$out/check"
for scenario in $cases; do
    dir="$out/$scenario"
    mkdir -p "$dir"
    assemble "$bundle/$scenario.s" "$dir/moi"
    "$cc" "$level" "$references[$scenario]" -o "$dir/c"
    print "$checks[$scenario]" > "$dir/expected"
    for name in moi c; do
        print "$scenario/${name}_sha256=$(digest "$dir/$name")" >> "$out/metadata.txt"
        "$dir/$name" > "$dir/actual"
        cmp "$dir/expected" "$dir/actual" || die "invalid checksum for $scenario/$name"
    done
    print "PASS $scenario checksum=$checks[$scenario]"
done
[[ $mode == --run ]] || exit 0
"$cc" -O2 -Wall -Wextra -Werror benchmarks/workloads/elapsed.c -o "$out/elapsed"
print "clock=CLOCK_MONOTONIC timer_sha256=$(digest "$out/elapsed")" >> "$out/metadata.txt"
result=0
typeset -A sample
for scenario in $cases; do
    dir="$out/$scenario"
    : > "$dir/rows.csv"
    for (( round=-4; round<runs; round++ )); do
        order=(moi c)
        if (( round % 2 )); then order=(c moi); fi
        for name in $order; do
            sample[$name]=$("$out/elapsed" "$dir/$name" "$dir/actual") || die "process timer failed"
            cmp -s "$dir/expected" "$dir/actual" || die "invalid checksum for $scenario/$name"
        done
        if (( round >= 0 )); then print "$sample[moi],$sample[c]" >> "$dir/rows.csv"; fi
    done
    # The shared Moi checker compares against three reference columns.
    # Repeat the same C observation without adding any synthetic pairs.
    awk -F, 'BEGIN {OFS=","} {print $1,$2,$2,$2}' "$dir/rows.csv" > "$dir/check.csv"
    code=0
    "$out/check" "$dir/check.csv" > "$dir/report.txt" || code=$?
    [[ $code == [013] ]] || die "invalid checker status $code"
    for key in ratio lower upper; do
        grep -Eq "^${key}_ppm=[0-9]+$" "$dir/report.txt" || die 'invalid checker report'
    done
    print "$scenario gate=$code"
    cat "$dir/report.txt"
    if grep -Eq '^upper_ppm=[0-9]{1,6}$' "$dir/report.txt"; then
        print "$scenario faster_than_c=yes"
    else
        print "$scenario faster_than_c=unproven"
    fi
    if (( code == 1 || result == 0 )); then result=$code; fi
done
exit "$result"
