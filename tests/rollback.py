"""Inject filesystem failures without touching the caller's installation."""
from pathlib import Path
import runpy
import tempfile
import unittest
from unittest.mock import patch

files = runpy.run_path("scripts/install-files.py")


class Rollback(unittest.TestCase):
    def test_backup_or_manifest_failure(self):
        with tempfile.TemporaryDirectory() as directory:
            dest = Path(directory) / "config"
            dest.write_text("personal")
            for step in ("archive", "save"):
                install = files["install"]
                with patch.dict(install.__globals__, {step: self.fail_write}):
                    with self.assertRaises(OSError):
                        install({}, dest, Path(directory), "link", False)
                self.assertFalse(dest.is_symlink())
                self.assertEqual(dest.read_text(), "personal")

    @staticmethod
    def fail_write(*args):
        raise OSError("simulated storage failure")


if __name__ == "__main__":
    unittest.main()
