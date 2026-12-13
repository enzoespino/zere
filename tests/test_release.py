"""Release files agree (the same checks CI runs on a tag)."""

import os
import re
import unittest

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def read(name):
    with open(os.path.join(ROOT, name)) as f:
        return f.read()


class Release(unittest.TestCase):
    def test_version_is_semver(self):
        self.assertRegex(read("VERSION").strip(), r"^\d+\.\d+\.\d+$")

    def test_changelog_starts_with_the_current_version(self):
        v = read("VERSION").strip()
        first = next(line for line in read("CHANGELOG.md").splitlines() if line.startswith("## "))
        self.assertIn(v, first)

    def test_ci_workflow_has_every_job(self):
        ci = read(".github/workflows/ci.yml")
        for job in ("check:", "shell:", "lua:", "qml:", "python:", "packages:", "release:"):
            self.assertRegex(ci, r"(?m)^  " + re.escape(job))


if __name__ == "__main__":
    unittest.main()
