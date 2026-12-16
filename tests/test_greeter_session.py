"""The session launcher written by `install/greeter.sh` (dry run): fast-login watchdog and shell syntax."""

import os
import subprocess
import unittest

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


class GreeterSessionTest(unittest.TestCase):
    def script(self):
        env = dict(os.environ, DRY="1")
        r = subprocess.run(
            ["bash", os.path.join(ROOT, "install", "greeter.sh"), "on"],
            capture_output=True, text=True, env=env, check=False, timeout=60,
        )
        out = r.stdout
        start = out.index("write /usr/local/bin/zere-session:")
        body = out[out.index("\n", start) + 1:]
        end = body.find("[dry-run] write /usr/local/bin/zere-greeter-start")
        return body[:end] if end != -1 else body

    def test_session_script_is_valid_shell(self):
        r = subprocess.run(["sh", "-n"], input=self.script(), capture_output=True, text=True, check=False)
        self.assertEqual(r.returncode, 0, r.stderr)

    def test_fast_login_fails_closed(self):
        s = self.script()
        self.assertIn("zere-locked", s)
        self.assertIn("loginctl terminate-session", s)
        self.assertIn("sleep 30", s)

    def test_shell_reports_when_it_locked(self):
        with open(os.path.join(ROOT, "shell", "session", "Session.qml"), encoding="utf-8") as fh:
            qml = fh.read()
        self.assertIn("zere-locked", qml)
        self.assertIn("desktopDrawn", qml)


if __name__ == "__main__":
    unittest.main()
