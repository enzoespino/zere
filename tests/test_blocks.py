"""The installer's block menu: run the real functions of install.sh with simulated answers."""
import subprocess
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SRC = (ROOT / "install" / "install.sh").read_text()
# The app-choosing part of install.sh: from "# 2b." up to the install_apps function.
PART = SRC[SRC.index("# 2b. Optional apps"):SRC.index("install_apps() {")]
# The tests feed answers through a pipe, but the installer only shows its menu on a terminal.
assert "[[ ! -t 0 ]]" in PART
PART = PART.replace("[[ ! -t 0 ]]", "false")

HARNESS = r'''
set -uo pipefail
REPO="%(root)s"
say() { :; }
warn() { echo "WARN: $*" >&2; }
list() { grep -v '^[[:space:]]*#' "$1" | grep -v '^[[:space:]]*$'; }
STEAM=0; YES=0
APPS_MODE="%(mode)s"; APPS_LIST=""; BLOCKS_LIST="%(blocks)s"
%(part)s
choose_apps
for k in "${APP_KEYS[@]}"; do [[ -n "${CHOSEN[$k]:-}" ]] && echo "CHOSEN:$k"; done
'''


def run(mode="", blocks="", answers=""):
    script = HARNESS % dict(root=ROOT, mode=mode, blocks=blocks, part=PART)
    r = subprocess.run(["bash", "-c", script], input=answers, capture_output=True, text=True)
    return {w[7:] for w in r.stdout.split() if w.startswith("CHOSEN:")}, r.stderr


def keys_of(block):
    out = set()
    for raw in (ROOT / "install" / "apps.txt").read_text().splitlines():
        if raw.strip() and not raw.startswith("#"):
            f = [x.strip() for x in raw.split("|")]
            if f[1] == block:
                out.add(f[0])
    return out


class BlocksTest(unittest.TestCase):
    def test_menu_only_essentials(self):
        got, _ = run(answers="1\n")
        self.assertEqual(got, set())

    def test_menu_everything(self):
        got, _ = run(answers="2\n")
        self.assertIn("heroic", got)
        self.assertIn("virtmanager", got)

    def test_menu_several_blocks_by_number(self):
        # 3 = choose blocks; then "2 3" = programming + gaming
        got, _ = run(answers="3\n2 3\n")
        self.assertEqual(got, keys_of("programming") | keys_of("gaming"))

    def test_menu_preset_work(self):
        got, _ = run(answers="3\nw\n")
        self.assertEqual(got, keys_of("daily") | keys_of("programming") | keys_of("productivity") | keys_of("social"))
        self.assertNotIn("heroic", got)

    def test_menu_preset_leisure_and_extra_block(self):
        got, _ = run(answers="3\nl 2\n")
        self.assertIn("heroic", got)
        self.assertIn("obs", got)
        self.assertIn("vscode", got)  # block 2 = programming, added by number
        self.assertNotIn("obsidian", got)

    def test_menu_empty_means_nothing(self):
        got, _ = run(answers="3\n\n")
        self.assertEqual(got, set())

    def test_blocks_flag(self):
        got, err = run(mode="blocks", blocks="gaming,social")
        self.assertEqual(got, keys_of("gaming") | keys_of("social"))
        self.assertNotIn("WARN", err)

    def test_unknown_block_warns(self):
        got, err = run(mode="blocks", blocks="nope")
        self.assertEqual(got, set())
        self.assertIn("Unknown", err)

    def test_recommended_without_terminal(self):
        got, _ = run(mode="recommended")
        self.assertEqual(got, {"zen", "bitwarden", "bw", "spotify", "vscode", "lazyvim"})


if __name__ == "__main__":
    unittest.main()
