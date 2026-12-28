"""Compare two clean differential-corpus.py reports on the same host.

Limits are provisional percentages for review, not release baselines.
Exit 0 for pass, 1 for regression, 2 for incomparable measurements.
"""
import argparse
import json
import statistics
from pathlib import Path


def metrics(report):
    count = report["samples"]
    if report["schemaVersion"] != 2 or type(count) is not int or count < 30:
        raise ValueError("require schema 2 and at least 30 samples")
    for role in ("reference", "candidate"):
        compiler = report[role]
        if compiler["dirty"] is not False or not compiler["revision"] or not compiler["binarySha256"]:
            raise ValueError("require clean compiler revisions and binary hashes")
    values = {}
    for case in report["cases"]:
        name = case["name"]
        if name in values or case["mode"] not in ("reject", "run", "known-divergence"):
            raise ValueError(f"duplicate or unknown case: {name}")
        row = values[name] = {}
        phases = ["compile"] if case["mode"] == "reject" else ["compile", "runtime"]
        for phase in phases:
            for key, unit in [(phase, "Ns"), (phase + "PeakRssBytes", "Bytes")]:
                series = case[key]["candidate"]
                if series is None:
                    raise ValueError(f"{name}: unmeasured {key}")
                samples = series["samples" + unit]
                if len(samples) != count or any(type(v) is not int or v <= 0 for v in samples):
                    raise ValueError(f"{name}: invalid {key} samples")
                if unit == "Bytes":
                    row[key] = (max(samples), 3)
                else:
                    limit = 2 if phase == "compile" else 1
                    row[key + ".median"] = (statistics.median(samples), limit)
                    row[key + ".p95"] = (sorted(samples)[(95 * count - 1) // 100], limit)
    if not values:
        raise ValueError("empty corpus")
    return values


def compare(before, after):
    for key in ("host", "targets", "manifestSha256", "reference", "warmups", "samples"):
        if before[key] != after[key]:
            raise ValueError(f"incompatible {key}")
    old, new = metrics(before), metrics(after)
    if old.keys() != new.keys():
        raise ValueError("different case sets")
    byName = {case["name"]: case for case in before["cases"]}
    failures = []
    for case in after["cases"]:
        name = case["name"]
        for key in ("sourceSha256", "mode", "diagnosticCodes", "result"):
            if byName[name].get(key) != case.get(key):
                raise ValueError(f"{name}: changed {key}")
        for key, (prior, limit) in old[name].items():
            current = new[name][key][0]
            if current * 100 > prior * (100 + limit):
                failures.append(f"{name} {key}: {prior} -> {current} (limit {limit}%)")
    return failures


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("baseline", type=Path)
    parser.add_argument("candidate", type=Path)
    args = parser.parse_args()
    try:
        failures = compare(json.loads(args.baseline.read_text()), json.loads(args.candidate.read_text()))
    except (ValueError, KeyError, TypeError, OSError, AttributeError) as error:
        parser.error(str(error))
    for failure in failures:
        print(failure)
    raise SystemExit(int(bool(failures)))
