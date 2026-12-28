#!/usr/bin/env python3
"""Check recovery boundaries, UTF-8 spans, determinism and parser termination."""

import json
import re
from pathlib import Path
import subprocess
import sys


def analyze(compiler, path, schema):
    result = subprocess.run(
        [compiler, "analyze", str(path), "--schema-version", str(schema)],
        capture_output=True, timeout=15,
    )
    assert result.returncode in (0, 1), (path, result.returncode, result.stderr)
    output = result.stdout.replace(b"\r\n", b"\n")
    document = json.loads(output)
    assert document["schemaVersion"] == schema
    assert (document["status"] == "error") == (result.returncode == 1)
    return output, document


def main():
    compiler = str(Path(sys.argv[1]).resolve())
    outputDir = Path(sys.argv[2])
    outputDir.mkdir(parents=True, exist_ok=True)
    fixtures = Path("bootstrap/fixtures")
    cases = {
        "AnalysisRecoveryBoundaries": ["missingCall", "missingMember", "missingBlock", "survives"],
        "AnalysisRecoveryDeclaration": ["unfinished", "survives"],
        "AnalysisIndependentSource": ["main"],
        "AnalysisBorrowIndependentSource": ["main"],
        "AnalysisDependentSource": ["main"],
    }
    semanticCodes = {
        "AnalysisIndependentSource": [4001, 4001, 4005],
        "AnalysisBorrowIndependentSource": [4001, 5001, 4001],
        "AnalysisDependentSource": [3001, 4001],
    }
    for name, expectedNames in cases.items():
        path = fixtures / f"{name}.moi"
        source = path.read_bytes()
        explicit, legacy = analyze(compiler, path, 1)
        default = subprocess.run([compiler, "analyze", str(path)], capture_output=True, timeout=15)
        assert default.returncode == 1
        assert default.stdout.replace(b"\r\n", b"\n") == explicit
        assert set(legacy) == {"schemaVersion", "status", "tokens", "symbols", "diagnostics"}
        assert len(legacy["diagnostics"]) == 1
        for schema in (2, 3):
            output, document = analyze(compiler, path, schema)
            assert analyze(compiler, path, schema)[0] == output, "nondeterministic recovery"
            (outputDir / f"{name}.schema{schema}.json").write_bytes(output)
            expected = fixtures / "expected" / f"{name}.schema{schema}.json"
            assert output == expected.read_bytes().replace(b"\r\n", b"\n"), expected
            names = [source[symbol["start"]:symbol["start"] + symbol["length"]].decode("utf-8")
                     for symbol in document["symbols"]]
            assert names == expectedNames, names
            if name in semanticCodes:
                assert [item["code"] for item in document["diagnostics"]] == semanticCodes[name]
            for diagnostic in document["diagnostics"]:
                assert 0 <= diagnostic["start"] <= diagnostic["end"] <= len(source)
                assert diagnostic["line"] == source[:diagnostic["start"]].count(b"\n") + 1
            if schema == 3 and name not in semanticCodes:
                assert any(node["kind"] == 37 for node in document["nodes"])
                if name == "AnalysisRecoveryBoundaries":
                    # Later valid bindings inside the first two broken functions survive.
                    for marker in (b"let kept = 40", b"let kept = 41"):
                        assert any(node["kind"] == 36 and node["start"] == source.index(marker)
                                   for node in document["nodes"])
        image = outputDir / f"{name}.mlbc"
        result = subprocess.run([compiler, str(path), str(image)], capture_output=True, timeout=15)
        assert result.returncode == 1 and not image.exists(), "build accepted incomplete source"
        if name in semanticCodes:
            expected = semanticCodes[name]
            for args in ([path, image], ["build", path, "-o", image], ["run", path]):
                result = subprocess.run([compiler, *args], capture_output=True, timeout=15)
                diagnostic = result.stdout + result.stderr
                codes = [int(code) for code in re.findall(rb"error\[MOISL(\d+)\]", diagnostic)]
                assert result.returncode == 1 and not image.exists(), (args, diagnostic)
                assert codes == expected, (args, diagnostic)
                if args[0] in ("build", "run"):
                    assert diagnostic.count(b" --> ") == len(expected), diagnostic

    # The editor's default budget of 100 must not truncate CLI builds.
    many = outputDir / "ManyErrors.moi"
    many.write_text("package sample\nfunc main(): int {\n" +
                    "".join(f"let value{i}: bool = 1\n" for i in range(105)) +
                    "return 0\n}\n")
    result = subprocess.run([compiler, "run", many], capture_output=True, timeout=15)
    assert result.returncode == 1 and (result.stdout + result.stderr).count(b"error[MOISL4001]") == 105

    project = outputDir / "project"
    (project / "model").mkdir(parents=True, exist_ok=True)
    (project / "moislang.properties").write_text(
        "project.name = errors\nproject.version = 0.1.0\nroot.package = demo\nsource.dir = .\n")
    (project / "model/Foo.moi").write_text(
        "package demo.model\npublic class Foo {\n public method f(): int {\n"
        " let first: bool = 7\n return 1\n }\n}\n")
    entry = project / "Main.moi"
    entry.write_text("package demo\nimport demo.model.Foo\nfunc main(): int {\n"
                     " let second: string = 8\n return Foo().f()\n}\n")
    reports = []
    for command in ("run", "build"):
        args = [compiler, command, entry]
        if command == "build":
            args.extend(["-o", project / "invalid.mlbc"])
        result = subprocess.run(args, capture_output=True, timeout=15)
        assert result.returncode == 1 and not (project / "invalid.mlbc").exists()
        reports.append(result.stdout + result.stderr)
    assert reports[0] == reports[1]
    assert re.findall(rb"(Foo|Main)\.moi:4:6", reports[0]) == [b"Foo", b"Main"], reports[0]

    # Editing may stop on any line, including an open call or nested block.
    source = (fixtures / "AnalysisRecoveryBoundaries.moi").read_bytes()
    prefixPath = outputDir / "EditingPrefix.moi"
    ends = [index + 1 for index, byte in enumerate(source) if byte == 10]
    for end in ends:
        prefixPath.write_bytes(source[:end])
        analyze(compiler, prefixPath, 3)
    for source in (b"package probe\n}}}}\nfunc survives(): int { return 42 }\n",
                   b"package probe\nfunc f(): int { let x = ; let y = ; return 0 }\n",
                   b"package probe\nfunc f(): int { pulsar work() }\nfunc survives(): int { return 42 }\n"):
        prefixPath.write_bytes(source)
        _, document = analyze(compiler, prefixPath, 3)
        if b"pulsar" in source:
            assert all(diagnostic["code"] != 2001 for diagnostic in document["diagnostics"])
    print("analysis recovery ok: schema 2/3, UTF-8 spans, surviving declarations and bounded progress")


if __name__ == "__main__":
    if len(sys.argv) == 4 and sys.argv[1] == "--compare":
        # Windows text-mode stdout adds CRLF; compare the serialized content exactly.
        expected = Path(sys.argv[2]).read_bytes().replace(b"\r\n", b"\n")
        actual = Path(sys.argv[3]).read_bytes().replace(b"\r\n", b"\n")
        assert actual == expected, f"snapshot differs: {sys.argv[3]}"
    else:
        main()
