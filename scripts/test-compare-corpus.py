import copy
import runpy
import unittest
from pathlib import Path


compare = runpy.run_path(str(Path(__file__).with_name("compare-corpus.py")))["compare"]


class GateTest(unittest.TestCase):
    def setUp(self):
        compiler = dict(revision="abc", binarySha256="123", dirty=False)
        case = dict(name="hello", mode="run", sourceSha256="abc", result={"exit": 0})
        for phase in ("compile", "runtime"):
            case[phase] = {"candidate": {"samplesNs": [100] * 30}}
            case[phase + "PeakRssBytes"] = {"candidate": {"samplesBytes": [100] * 30}}
        self.base = dict(schemaVersion=2, samples=30, warmups=3, host="host", targets="vm",
                         manifestSha256="abc", reference=compiler, candidate=compiler.copy(), cases=[case])
        self.new = copy.deepcopy(self.base)
        self.case = self.new["cases"][0]

    def testBoundary(self):
        self.case["compile"]["candidate"]["samplesNs"] = [102] * 30
        self.assertEqual(compare(self.base, self.new), [])

    def testRegressions(self):
        self.case["runtime"]["candidate"]["samplesNs"][:2] = [120, 120]
        self.case["compilePeakRssBytes"]["candidate"]["samplesBytes"][0] = 104
        self.case["compile"]["candidate"]["samplesNs"] = [103] * 30
        self.assertEqual(len(compare(self.base, self.new)), 4)

    def testRejectIncomparable(self):
        for change in (dict(host="other"), dict(samples=29), dict(cases=[]),
                       dict(candidate={"dirty": True}), dict(cases=[self.case, self.case])):
            with self.assertRaises(ValueError):
                compare(self.base, {**self.new, **change})

    def testMissingMemory(self):
        self.case["runtimePeakRssBytes"]["candidate"] = None
        with self.assertRaises(ValueError):
            compare(self.base, self.new)


if __name__ == "__main__":
    unittest.main()
