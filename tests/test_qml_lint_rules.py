"""tools/qml_lint.py must catch a double quote inside a double-quoted log message (it broke the whole shell once)."""

import os
import subprocess
import sys
import unittest

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LINT = os.path.join(ROOT, "tools", "qml_lint.py")


class QmlLintRulesTest(unittest.TestCase):
    def lint(self, body):
        # The linter walks the repo; a throw-away file under shell/ is the only way to feed it a case.
        path = os.path.join(ROOT, "shell", "zz_lint_probe.qml")
        try:
            with open(path, "w", encoding="utf-8") as fh:
                fh.write("import QtQuick\nItem {\n    Component.onCompleted: " + body + "\n}\n")
            return subprocess.run([sys.executable, LINT], capture_output=True, text=True, check=False)
        finally:
            if os.path.exists(path):
                os.remove(path)

    def test_nested_quotes_are_reported(self):
        r = self.lint('console.warn("it comes with the "Video" app")')
        self.assertNotEqual(r.returncode, 0)
        self.assertIn("unescaped double quote", r.stdout)

    def test_escaped_and_plain_messages_pass(self):
        r = self.lint('console.warn("it comes with the \\"Video\\" app (" + 1 + ")")')
        self.assertEqual(r.returncode, 0, r.stdout)


if __name__ == "__main__":
    unittest.main()
