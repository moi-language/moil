"""Generate the Moi standard library reference and check source compatibility."""
import argparse
import html
import io
from pathlib import Path
import re
import subprocess
import zipfile

ROOT = Path(__file__).resolve().parents[1]
LIBRARY = ROOT / "bootstrap/library"
REFERENCE = ROOT / "docs/stdlib.md"
BASELINE = "v0.1.0-preview.12"
TYPE = re.compile(r"^(public class|public enum|interface|trait|enum|private class|class) (\w+)")
MEMBER = re.compile(r"public (?:(?:static|pulsar) )?(?:method |constructor\(|var )")


def declarations(source, defaults):
    """Read the library's one-line declaration headers, retaining generic bounds."""
    package = owner = kind = ""
    comments = []
    for raw in source.splitlines():
        line = raw.strip()
        if line.startswith("///"):
            comments.append(line[3:].strip())
            continue
        description = " ".join(comments)
        comments.clear()
        signature = line.partition("{")[0].strip().rstrip(";")
        if raw.startswith("package "):
            package = line.split()[1]
        elif match := TYPE.match(raw):
            kind, name = match.groups()
            if kind == "public enum":
                kind = "enum"
            owner = name if kind in ("public class", "interface", "trait", "enum") else ""
            if owner:
                yield (package, owner, signature), description
        elif match := re.match(r"^impl .+ for (\w+)", raw):
            kind, owner = "impl", match.group(1)
            yield (package, owner, signature), description
        elif raw.startswith("public func "):
            name = re.match(r"public func (\w+)", line).group(1)
            yield (package, name, signature), description
        elif raw.startswith("}"):
            owner = kind = ""
        elif owner and (MEMBER.match(line) or
                        (kind in ("interface", "trait") and line.startswith("method "))):
            if defaults is not None and kind == "interface" and "{" in line:
                defaults.add((package, owner, signature))
            if "(" in signature and signature.count("(") != signature.count(")"):
                raise ValueError(f"Unsupported multiline declaration in {owner} {signature}")
            yield (package, owner, signature), description
        elif kind == "enum" and re.fullmatch(r"    \w+(?:\(.*\))?,?", raw.rstrip()):
            yield (package, owner, line.rstrip(",")), description
        elif line.startswith("public ") and kind not in ("private class", "class"):
            raise ValueError(f"Unsupported public declaration in {package} {signature}")


def inventory(sources, defaults=None):
    result = {}
    for source in sources:
        for key, description in declarations(source, defaults):
            if not key[0] or key in result:
                raise ValueError(f"Missing package or duplicate declaration {key}")
            result[key] = description
    if not result:
        raise ValueError("Empty library inventory")
    return result


def previous(revision):
    archive = subprocess.check_output(
        ["git", "archive", "--format=zip", revision, "bootstrap/library"], cwd=ROOT)
    with zipfile.ZipFile(io.BytesIO(archive)) as files:
        return inventory(files.read(name).decode() for name in files.namelist()
                         if name.endswith(".moi"))


def result_enum_baseline(before):
    """Translate the preview's open Result contract to its closed enum API (#169, #183).

    Preserve checks for every existing method, both payloads and their bounds.
    No third-party implementations are possible after this breaking change.
    """
    core = "moilang.library.core"
    result = (core, "Result")
    old = (*result, "interface Result<T, E: Error>")
    if old not in before:
        return before
    baseline = dict(before)
    baseline[(*result, "public enum Result<T, E: Error>")] = baseline.pop(old)
    for key in before:
        if key[:2] == result and key[2].startswith("method "):
            baseline[(*result, "public " + key[2])] = baseline.pop(key)
    for name, parameters, parent, argument, payload in (
        ("Success", "T", "T, void", "payload", "T"),
        ("Failure", "E: Error", "void, E", "reason", "E"),
    ):
        owner = core, name
        header = (*owner, f"public class {name}<{parameters}> : Result<{parent}>")
        ctor = (*owner, f"public constructor({argument}: {payload})")
        variant = f"{name}({payload})"
        baseline[(*result, variant)] = ""
        if header in baseline and ctor in baseline:
            baseline[(*owner, f"public enum {name}<{parameters}>")] = baseline.pop(header)
            baseline[(*owner, variant)] = baseline.pop(ctor)
    return baseline


def regressions(before, after, defaults=()):
    before = result_enum_baseline(before)
    # These additions preserve the old interfaces and four-argument call (#204).
    before = dict(before)
    # Fixed native arrays can no longer be resized by public APIs (#216).
    # Accept only the exact replacement, retaining documentation checks.
    for package, owner, old, new in (
        ("collections.array", "Array", "public method appendTo(target: T[]): void",
         "public method appendInto(target: Array<T>): void"),
        ("serialization.json", "JsonString", "public method appendQuoted(output: int32[], value: int32[]): void",
         "public method appendQuoted(output: Array<int32>, value: int32[]): void"),
        ("text.format", "DecimalDigits", "public method append(output: int32[], value: int32): void",
         "public method append(output: Array<int32>, value: int32): void"),
        ("text.utf16", "Utf16", "public static method append(units: int32[], point: int32): bool",
         "public static method append(units: Array<int32>, point: int32): bool"),
        ("text.utf8", "Utf8Encoder", "public method append(output: int32[], value: int32): bool",
         "public method append(output: Array<int32>, value: int32): bool"),
    ):
        key = ("moilang.library." + package, owner, old)
        updated = (*key[:2], new)
        if key in before and key not in after and updated in after:
            before[updated] = before.pop(key)
    for owner, old, suffix in (
        ("Duration", "public class Duration : Comparable<Duration>, Equatable<Duration>", ", DateSpan"),
        ("LocalDate", "public class LocalDate", " : Comparable<LocalDate>"),
        ("LocalTime", "public constructor(hour: int32, minute: int32, second: int32, millisecond: int32)", "..."),
    ):
        key = ("moilang.library.time", owner, old)
        signature = old[:-1] + suffix + ")" if suffix == "..." else old + suffix
        updated = (*key[:2], signature)
        if key in before and key not in after and updated in after:
            before[updated] = before.pop(key)
    contracts = {(package, owner) for package, owner, signature in before
                 if signature.startswith(("interface ", "trait "))}
    for key in sorted(before.keys() | after.keys()):
        label = " ".join(key)
        if key not in after:
            yield f"Removed or changed {label}"
        elif key not in before and key not in defaults and key[:2] in contracts and key[2].startswith(("method ", "public method ")):
            yield f"New requirement for existing implementers {label}"
        elif not after[key] and (before.get(key) or
                (key not in before and key[2].startswith(("public ", "method ", "interface ", "trait ", "enum ")))):
            yield f"Missing Moidoks for {label}"


def render(api, example):
    tick = "`"
    lines = ["# Moi standard library", "",
             "Generated by [Moidoks](workflows/maintenance.md#moidoks) from the preview library. "
             "Each package lists its declarations and available source comments.", "",
             "## Installed example", "", "This program exits with code 42.", "",
             tick * 3 + "moi", example.strip(), tick * 3, "", "## Packages", ""]
    for package in sorted({key[0] for key in api}):
        lines.append(f"- [{package}](#{package.replace('.', '').lower()})")
    lastPackage = lastOwner = None
    for (package, owner, signature), description in sorted(api.items(), key=lambda item: item[0][:2]):
        if package != lastPackage:
            lines.extend(["", f"## {package}"])
            lastPackage, lastOwner = package, None
        if owner != lastOwner:
            lines.extend(["", f"### {owner}", ""])
            lastOwner = owner
        entry = f"- {tick}{signature}{tick}"
        if description:
            entry += " — " + html.escape(description, quote=False)
        lines.append(entry)
    return "\n".join(lines) + "\n"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--write", action="store_true")
    parser.add_argument("--base", help="Also protect declarations on the PR base")
    args = parser.parse_args()
    paths = sorted(LIBRARY.rglob("*.moi"), key=lambda path: path.as_posix())
    defaults = set()
    api = inventory((path.read_text(encoding="utf-8") for path in paths), defaults)
    example = (ROOT / "scripts/fixtures/installed.moi").read_text(encoding="utf-8")
    reference = render(api, example)
    if args.write:
        REFERENCE.write_bytes(reference.encode())
    elif not REFERENCE.exists() or REFERENCE.read_bytes() != reference.encode():
        raise SystemExit("Stale docs/stdlib.md. Run python3 scripts/moidoks.py --write")
    for revision in filter(None, (BASELINE, args.base)):
        errors = list(regressions(previous(revision), api, defaults))
        if errors:
            raise SystemExit(f"Against {revision}\n" + "\n".join(errors))
    print(f"Moidoks checked {len(api)} declarations across {len(paths)} files")


if __name__ == "__main__":
    main()
