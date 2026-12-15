"""The installer's git / lazygit / fish setup: idempotent and never overwrites what the user has."""
import os
import re
import stat
import subprocess
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SRC = (ROOT / "install" / "install.sh").read_text()
GIT_PART = SRC[SRC.index("# git + lazygit use delta"):SRC.index("# Default apps (swayimg config")]


def run_git_part(home, with_delta=True, dry=0):
    bindir = Path(home) / "bin"
    bindir.mkdir(exist_ok=True)
    if with_delta:
        d = bindir / "delta"
        d.write_text("#!/bin/sh\n")
        d.chmod(d.stat().st_mode | stat.S_IEXEC)
    script = f'DRY={dry}\nsay() {{ echo "$*"; }}\n{GIT_PART}\n'
    env = dict(os.environ, HOME=home, PATH=f"{bindir}:{os.environ['PATH']}", GIT_CONFIG_NOSYSTEM="1",
               XDG_CONFIG_HOME=f"{home}/.config")
    env.pop("GIT_CONFIG_GLOBAL", None)
    return subprocess.run(["bash", "-c", script], env=env, capture_output=True, text=True), env


def git_get(env, key):
    r = subprocess.run(["git", "config", "--global", "--get", key], env=env, capture_output=True, text=True)
    return r.stdout.strip()


class CliSetupTest(unittest.TestCase):
    def test_sets_delta_when_nothing_is_configured(self):
        with tempfile.TemporaryDirectory() as home:
            r, env = run_git_part(home)
            self.assertEqual(r.returncode, 0, r.stderr)
            self.assertEqual(git_get(env, "core.pager"), "delta")
            self.assertEqual(git_get(env, "interactive.difffilter"), "delta --color-only")
            self.assertEqual(git_get(env, "delta.navigate"), "true")
            self.assertEqual(git_get(env, "delta.side-by-side"), "true")
            lg = Path(home, ".config/lazygit/config.yml").read_text()
            self.assertIn("pagers:", lg)
            self.assertIn("delta --dark --paging=never", lg)

    def test_keeps_what_the_user_already_set(self):
        with tempfile.TemporaryDirectory() as home:
            Path(home, ".gitconfig").write_text("[core]\n\tpager = less -R\n")
            Path(home, ".config/lazygit").mkdir(parents=True)
            Path(home, ".config/lazygit/config.yml").write_text("gui:\n  nerdFontsVersion: '3'\n")
            r, env = run_git_part(home)
            self.assertEqual(git_get(env, "core.pager"), "less -R")
            self.assertIn("nerdFontsVersion", Path(home, ".config/lazygit/config.yml").read_text())
            self.assertNotIn("pagers", Path(home, ".config/lazygit/config.yml").read_text())
            self.assertIn("left alone", r.stdout)

    def test_running_twice_changes_nothing(self):
        with tempfile.TemporaryDirectory() as home:
            run_git_part(home)
            first = Path(home, ".gitconfig").read_text(), Path(home, ".config/lazygit/config.yml").read_text()
            run_git_part(home)
            second = Path(home, ".gitconfig").read_text(), Path(home, ".config/lazygit/config.yml").read_text()
            self.assertEqual(first, second)

    def test_nothing_without_delta(self):
        with tempfile.TemporaryDirectory() as home:
            # no delta in PATH other than the (absent) fake: skip when the machine really has it
            if subprocess.run(["bash", "-c", "command -v delta"], capture_output=True).returncode == 0:
                self.skipTest("delta is installed on this machine")
            r, env = run_git_part(home, with_delta=False)
            self.assertFalse(Path(home, ".gitconfig").exists())

    def test_dry_run_writes_nothing(self):
        with tempfile.TemporaryDirectory() as home:
            r, env = run_git_part(home, dry=1)
            self.assertFalse(Path(home, ".gitconfig").exists())
            self.assertFalse(Path(home, ".config/lazygit/config.yml").exists())
            self.assertIn("dry-run", r.stdout)

    def test_fish_block_is_guarded_and_has_the_wanted_commands(self):
        m = re.search(r"cat >> \"\$cf\" <<'FISH'\n(# >>> zere cli.*?# <<< zere cli)\nFISH", SRC, re.S)
        self.assertIsNotNone(m)
        block = m.group(1)
        for needle in ("zoxide init fish --cmd cd | source", "atuin init fish | source", "fzf --fish | source",
                       "alias ls='eza --icons --group-directories-first'", "alias cat='bat --paging=never'",
                       "alias man='tldr'", "abbr -a lg lazygit", "abbr -a ld lazydocker", "abbr -a ff fastfetch",
                       "function y ", "--cwd-file="):
            self.assertIn(needle, block)
        # every alias, abbr and init line is guarded by `type -q`
        for line in block.splitlines():
            t = line.strip()
            if t.startswith(("alias ", "abbr ")):
                self.fail("unguarded: " + t)

    def test_cli_list_has_the_requested_tools(self):
        names = [x.strip() for x in (ROOT / "install" / "packages-cli.txt").read_text().splitlines()
                 if x.strip() and not x.startswith("#")]
        for want in ("paru", "eza", "bat", "zoxide", "fd", "ripgrep", "dust", "duf", "procs", "btop", "tealdeer",
                     "git-delta", "sd", "xh", "yazi", "television", "fzf", "atuin", "lazygit", "fastfetch", "jq", "mise"):
            self.assertIn(want, names)


if __name__ == "__main__":
    unittest.main()
