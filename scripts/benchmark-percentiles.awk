# awk -f scripts/benchmark-percentiles.awk samples.csv
# Input from benchmark-{io,pulsars}.sh or mpkg benchmark-fetch.zsh.
# Nearest rank, except mpkg reports the midpoint for even-sized medians.
# With -v gate=1 require paired trials, measurable targeted gains and no
# >5% regression at any reported percentile. -v goals=1 also enforces
# the engineering targets. A noisy run cannot qualify by median alone.
BEGIN { FS = OFS = "," }
function target(mode) {
    if (mode == "cold") return 4
    if (mode == "warm") return 2.5
    if (mode == "offline" || mode == "partial") return 1
    if (mode == "file") return 4
    if (mode == "bytes" || mode == "materialize") return 6
    if (mode == "pool") return 10
    if (mode == "small" || mode == "capture" || mode == "park") return 1
    return 0
}
function percentile(key, rank,    n,pos) {
    n = total[key]
    pos = int((rank*n+99)/100)
    if (fetch && rank == 50 && n % 2 == 0) return (seconds[key,pos]+seconds[key,pos+1])/2
    return seconds[key,pos]
}
function check(pair, rank, ratio,    b,a,prior,current) {
    b = pair OFS "before"
    a = pair OFS "after"
    prior = percentile(b,rank)
    current = percentile(a,rank)
    if (prior <= 0 || current <= 0 || current > prior * 1.05 ||
        (rank == 50 && ratio && (current >= prior || (goals && current * ratio > prior)))) {
        print "unqualified", pair, "p" rank, prior, current > "/dev/stderr"
        failed = 1
    }
}
NR == 1 {
    if ($0 == "mode,version,trial,ms") {
        fetch = 1
        unit = "workload"
        next
    }
    if ($1 != "mode" || $3 != "round" || $4 != "variant" || $5 != "seconds" || $8 != "rssBytes") {
        invalid = 1
        exit 2
    }
    unit = $2
    next
}
{
    if (fetch) {
        if (NF != 4 || ($2 != "old" && $2 != "new") || $3 !~ /^[0-9]+$/ || $4 !~ /^[0-9]+([.][0-9]+)?$/) {
            invalid = 1
            exit 2
        }
        variant = ($2 == "old" ? "before" : "after")
        if (!($1 in initial)) initial[$1] = $3
        trial = $3 - initial[$1] + 1
        key = $1 OFS "fetch" OFS variant
        pair = $1 OFS "fetch"
        elapsed = $4 / 1000
    } else {
        if (NF != 10 || $5 !~ /^[0-9]+([.][0-9]+)?$/ || $8 !~ /^[0-9]+$/) {
            invalid = 1
            exit 2
        }
        key = $1 OFS $2 OFS $4
        pair = $1 OFS $2
        elapsed = $5
        trial = $3
        variant = $4
    }
    if (gate || goals) {
        if (trial !~ /^[1-9][0-9]*$/ || (variant != "before" && variant != "after") || seen[key,trial]++) {
            invalid = 1
            exit 2
        }
        pairs[pair] = target($1)
    }
    if (!(key in total)) keys[++groups] = key
    n = ++total[key]
    while (n > 1 && seconds[key,n-1] > elapsed + 0) {
        seconds[key,n] = seconds[key,n-1]
        n--
    }
    seconds[key,n] = elapsed + 0
    if (fetch) next
    if ($8 + 0 > rss[key]) rss[key] = $8 + 0
    cpu[key] += $6 + $7
    switches[key] += $9 + $10
}
END {
    if (invalid || !groups) exit 2
    print "mode", unit, "variant", "samples", "p50Seconds", "p95Seconds", "p99Seconds", "maxRssBytes", "meanCpuSeconds", "meanContextSwitches"
    for (i = 1; i <= groups; i++) {
        key = keys[i]
        n = total[key]
        print key, n, percentile(key,50), percentile(key,95), percentile(key,99), rss[key], (fetch ? "" : cpu[key]/n), (fetch ? "" : switches[key]/n)
        if (gate || goals) {
            if (n < 30) invalid = 1
            for (r = 1; r <= n; r++) if (!seen[key,r]) invalid = 1
        }
    }
    for (pair in pairs) {
        if (total[pair OFS "before"] != total[pair OFS "after"]) invalid = 1
        if (invalid) continue
        check(pair, 50, pairs[pair])
        check(pair, 95, 0)
        check(pair, 99, 0)
    }
    if (invalid) { print "need at least 30 complete pairs per case" > "/dev/stderr"; exit 2 }
    if (failed) exit 1
}
