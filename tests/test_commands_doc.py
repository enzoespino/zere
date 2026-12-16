"""The `zere` command and docs/COMMANDS.md agree, and the renamed commands stay renamed."""

import os
import re
import subprocess
import tempfile
import unittest

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ZERE = os.path.join(ROOT, "bin", "zere")


def read(path):
    with open(os.path.join(ROOT, path)) as f:
        return f.read()


def dispatch_names():
    """The commands of the final `case` in bin/zere."""
    src = read("bin/zere")
    block = src[src.index('case "${1:-}" in\n  stats)'):]
    return re.findall(r"(?m)^  ([a-z][a-z-]*)\)", block)


def zere(*args):
    with tempfile.TemporaryDirectory() as home:
        env = dict(os.environ, HOME=home, XDG_STATE_HOME=os.path.join(home, "state"))
        return subprocess.run(["bash", ZERE, *args], env=env, capture_output=True, text=True, timeout=30)


class Commands(unittest.TestCase):
    def test_every_command_is_documented_and_in_the_help(self):
        doc = read("docs/COMMANDS.md")
        header = read("bin/zere").split("set -uo pipefail")[0]
        names = dispatch_names()
        self.assertGreater(len(names), 15)
        for name in names:
            self.assertIn("`zere %s" % name, doc, name + " is not in docs/COMMANDS.md")
            self.assertRegex(header, r"(?m)^#   %s[ \n]" % re.escape(name), name + " is not in the help header")

    def test_renamed_commands(self):
        names = dispatch_names()
        self.assertIn("status", names)
        self.assertIn("update", names)
        self.assertIn("upgrade", names)
        self.assertNotIn("doctor", names)
        self.assertNotIn("updates-count", names)

    def test_update_takes_no_flags_and_upgrade_knows_its_own(self):
        r = zere("update", "--check")
        self.assertEqual(r.returncode, 2, r.stdout + r.stderr)
        self.assertIn("upgrade", r.stdout + r.stderr)
        r = zere("upgrade", "--system")
        self.assertEqual(r.returncode, 2, r.stdout + r.stderr)
        r = zere("upgrade", "--set-remote")
        self.assertEqual(r.returncode, 2, r.stdout + r.stderr)
        r = zere("upgrade", "--set-remote", "ftp://nope")
        self.assertEqual(r.returncode, 2, r.stdout + r.stderr)

    def test_the_bar_helper_replaces_updates_count(self):
        script = os.path.join(ROOT, "compositor", "scripts", "zere-updates-count")
        self.assertTrue(os.access(script, os.X_OK))
        r = subprocess.run([script], capture_output=True, text=True, timeout=30,
                           env=dict(os.environ, PATH="/usr/bin:/bin"))
        self.assertRegex(r.stdout.strip(), r"^repo=\d+ aur=\d+$")
        for qml in ("shell/bar/Updates.qml", "shell/dropdown/UpdatesDropdown.qml"):
            self.assertIn("zere-updates-count", read(qml))
            self.assertNotIn("zere updates-count", read(qml))

    def test_no_stale_names_anywhere(self):
        for doc in ("README.md", "docs/REAL-PC.md", "docs/GREETER.md", "docs/COMMANDS.md", "bin/zere"):
            text = read(doc)
            self.assertNotIn("zere doctor", text, doc)
            self.assertNotIn("update --system", text, doc)
        self.assertFalse(os.path.exists(os.path.join(ROOT, "install", "omarchy-cleanup.sh")))


if __name__ == "__main__":
    unittest.main()
