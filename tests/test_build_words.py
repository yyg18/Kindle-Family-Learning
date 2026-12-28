import importlib.util
from pathlib import Path
import tempfile
import unittest
import csv

ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location("build_words", ROOT / "tools/build_words.py")
mod = importlib.util.module_from_spec(spec)
spec.loader.exec_module(mod)


class BuildWordsTests(unittest.TestCase):
    def test_demo_reproducible(self):
        with tempfile.TemporaryDirectory() as d:
            p = Path(d) / "demo.lua"
            self.assertEqual(mod.build(ROOT / "examples/demo-words.csv", p), 84)
            self.assertEqual(p.read_bytes(), (ROOT / "familylearning.koplugin/family_words.lua").read_bytes())

    def test_duplicate_rejected(self):
        with tempfile.TemporaryDirectory() as d:
            src = Path(d) / "bad.csv"
            with (ROOT / "examples/demo-words.csv").open(encoding="utf-8") as f:
                rows = list(csv.DictReader(f))
            with src.open("w", encoding="utf-8", newline="") as f:
                w = csv.DictWriter(f, fieldnames=mod.FIELDS)
                w.writeheader()
                w.writerows([rows[0], rows[0]])
            with self.assertRaises(ValueError):
                mod.build(src, Path(d) / "out.lua")

    def test_escape(self):
        self.assertEqual(mod.quote('a"b\\c\n'), '"a\\"b\\\\c\\n"')


if __name__ == "__main__":
    unittest.main()
