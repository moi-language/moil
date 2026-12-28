"""Check the measurement summaries without invoking a compiler."""
import runpy
import unittest
from pathlib import Path


corpus = runpy.run_path(str(Path(__file__).with_name("differential-corpus.py")))


class SummaryTest(unittest.TestCase):
    def testNearestRank(self):
        for count, expected in [(1, 1), (19, 19), (20, 19), (30, 29), (100, 95)]:
            with self.subTest(count=count):
                samples = list(range(count, 0, -1))
                timing = corpus["summary"](samples)
                memory = corpus["memorySummary"](samples)
                self.assertEqual(timing["p95Ns"], expected)
                self.assertEqual(memory["p95Bytes"], expected)
                self.assertEqual(samples, list(range(count, 0, -1)))
                self.assertEqual(timing["samplesNs"], memory["samplesBytes"])

    def testOutlier(self):
        report = corpus["summary"]([999] + [3] * 19)
        self.assertEqual(report["medianNs"], 3)
        self.assertEqual(report["p95Ns"], 3)
        self.assertEqual(report["maxNs"], 999)


if __name__ == "__main__":
    unittest.main()
