import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

HERE = Path(__file__).resolve().parent


class ShippedBadge(unittest.TestCase):
    def invoke(self, directory):
        return subprocess.run([sys.executable, HERE.parent / "shipped-badge.py",
                               directory, directory / "badge.json"], capture_output=True, text=True)

    def test_real_shipped_counts(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            (root / "report.json").write_bytes((HERE / "fixtures/shipped-report.json").read_bytes())
            result = self.invoke(root)
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertEqual(result.stdout.strip(), "2.23%")
            self.assertEqual(json.loads((root / "badge.json").read_text()),
                             dict(schemaVersion=1, label="shipped proven", message="2.23%", color="red"))

    def test_code_outside_shipped_tree_refuses(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            report = json.loads((HERE / "fixtures/shipped-report.json").read_text())
            report["summary"]["all"]["everything_else"]["sloc"] = 10
            (root / "report.json").write_text(json.dumps(report))
            result = self.invoke(root)
            self.assertNotEqual(result.returncode, 0)
            self.assertIn("outside the shipped tree", result.stderr)
            self.assertFalse((root / "badge.json").exists())

    def test_missing_inputs_leave_previous_badge(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            (root / "badge.json").write_text("previous")
            for report in (None, {}, {"shipped_tree": {"total": {"proven": 0}}}):
                if report is not None:
                    (root / "report.json").write_text(json.dumps(report))
                result = self.invoke(root)
                self.assertNotEqual(result.returncode, 0)
                self.assertTrue(result.stderr)
                self.assertEqual((root / "badge.json").read_text(), "previous")
