"""bin/zere-stats must print valid JSON with the keys the shell reads, on any Linux machine."""
import json
import os
import subprocess
import sys
import tempfile
import unittest

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


class Stats(unittest.TestCase):
    def snapshot(self, *args):
        env = dict(os.environ, XDG_RUNTIME_DIR=tempfile.mkdtemp(prefix="zere-test-"))
        out = subprocess.run([sys.executable, os.path.join(ROOT, "bin", "zere-stats"), *args],
                             capture_output=True, text=True, timeout=30, env=env)
        self.assertEqual(out.returncode, 0, out.stderr)
        return json.loads(out.stdout)

    def test_light_snapshot_keys(self):
        d = self.snapshot("--light")
        for key in ("cpu", "mem", "temps"):
            self.assertIn(key, d)
        self.assertIsInstance(d["temps"], list)

    def test_full_snapshot_has_processes(self):
        d = self.snapshot()
        self.assertIn("procs", d)


if __name__ == "__main__":
    unittest.main()
