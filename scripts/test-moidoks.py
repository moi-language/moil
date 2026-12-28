"""Regression fixtures for the source-to-reference contract."""
from pathlib import Path
import sys
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parent))
from moidoks import inventory, regressions, render

SOURCE = """package sample.core
/// One item.
/// The caller owns it.
public class Box<T> {
    /// Internal detail.
    private method hidden(): T { return item }
    /// Transform the item.
    public method map<U>(f: func(T) -> U): Box<U> { return Box<U>(f(item)) }
}
impl Error for Box<T> {
    /// Return the error code.
    public method code(): int32 { return 1 }
}
"""


class MoidoksTests(unittest.TestCase):
    def testFixedArrayOutputMigration(self):
        key = ("moilang.library.text.utf8", "Utf8Encoder", "public method append(output: int32[], value: int32): bool")
        updated = (*key[:2], key[2].replace("int32[]", "Array<int32>"))
        self.assertEqual([], list(regressions({key: "doc"}, {updated: "doc"})))
        for invalid in ({}, {updated: ""}, {(*key[:2], updated[2].replace("bool", "void")): "doc"}):
            self.assertTrue(list(regressions({key: "doc"}, invalid)))

    def test_optional_milliseconds_preserve_explicit_argument(self):
        key = ("moilang.library.time", "LocalTime",
               "public constructor(hour: int32, minute: int32, second: int32, millisecond: int32)")
        optional = (*key[:2], key[2][:-1] + "...)")
        self.assertEqual([], list(regressions({key: "doc"}, {optional: "doc"})))
        self.assertTrue(list(regressions({key: "doc"}, {})))

    def compare(self, source):
        return list(regressions(inventory([SOURCE]), inventory([source])))

    def testReference(self):
        reference = render(inventory([SOURCE]), "sample")
        for part in ["public class Box<T>", "One item. The caller owns it.",
                     "map<U>(f: func(T) -> U): Box<U>", "Transform the item.",
                     "code(): int32", "Return the error code."]:
            self.assertIn(part, reference)
        for part in ["hidden", "Internal detail", "return Box"]:
            self.assertNotIn(part, reference)

    def testRemovedMethod(self):
        self.assertTrue(self.compare(SOURCE.replace("public method map", "private method map")))

    def testChangedGeneric(self):
        self.assertTrue(self.compare(SOURCE.replace(": Box<U>", ": Box<T>")))

    def testLostDocumentation(self):
        self.assertTrue(self.compare(SOURCE.replace("/// Transform the item.", "")))

    def testExistingImplementers(self):
        for kind in ("interface", "trait"):
            with self.subTest(kind=kind):
                contract = f"/// Time source.\n{kind} Clock {{\n    /// Read time.\n    method now(): int;\n}}"
                extended = contract.replace("}", "    /// Next tick.\n    method next(): int;\n}")
                self.assertFalse(self.compare(SOURCE + extended))
                errors = list(regressions(inventory([SOURCE + contract]), inventory([SOURCE + extended])))
                self.assertEqual(len(errors), 1)
                self.assertIn("existing implementers", errors[0])

    def testDefaultMethod(self):
        contract = "interface Clock {\n}"
        extended = contract.replace("}", "    /// Next tick.\n    method next(): int { return 1 }\n}")
        defaults = set()
        api = inventory([SOURCE + extended], defaults)
        self.assertFalse(list(regressions(inventory([SOURCE + contract]), api, defaults)))

    def testAddition(self):
        extra = "    public method get(): T { return item }\n"
        self.assertTrue(self.compare(SOURCE.replace("    /// Internal", extra + "    /// Internal")))
        documented = "    /// Read the item.\n" + extra
        self.assertFalse(self.compare(SOURCE.replace("    /// Internal", documented + "    /// Internal")))

    def testResultEnumMigration(self):
        before = inventory(["""package moilang.library.core
interface Result<T, E: Error> {
    method isSuccess(): bool;
}
"""])
        source = """package moilang.library.core
/// Result.
public enum Result<T, E: Error> {
    Success(T)
    Failure(E)
    /// Test the variant.
    public method isSuccess(): bool {}
}
"""
        self.assertFalse(list(regressions(before, inventory([source]))))
        for change in ("Success(T)", "Failure(E)", "E: Error", "isSuccess"):
            changed = inventory([source.replace(change, "Other")])
            self.assertTrue(list(regressions(before, changed)))

    def testScope(self):
        api = inventory(["""package sample
/// Unattached.

public class A {
    public method id(): int { return 1 }
}
public class B {
    /// Second.
    public method id(): int { return 2 }
}
"""])
        self.assertEqual(api["sample", "A", "public class A"], "")
        self.assertEqual(api["sample", "A", "public method id(): int"], "")
        self.assertEqual(api["sample", "B", "public method id(): int"], "Second.")

    def testMalformedHeader(self):
        with self.assertRaises(ValueError):
            inventory([SOURCE.replace("map<U>(", "map<U>(\n")])

    def testUnknownPublicDeclaration(self):
        with self.assertRaises(ValueError):
            inventory([SOURCE + "public unknown Widget {}"])

    def testEditedDescriptionUpdatesReference(self):
        edited = SOURCE.replace("One item.", "One stored item.")
        self.assertFalse(self.compare(edited))
        self.assertNotEqual(render(inventory([SOURCE]), "sample"),
                            render(inventory([edited]), "sample"))


if __name__ == "__main__":
    unittest.main()
