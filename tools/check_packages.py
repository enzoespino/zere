#!/usr/bin/env python3
"""Do the packages Zere installs exist? (the mistake that bit us: `ultimaker-cura` is not a package.)

Reads install/packages*.txt and install/apps.txt, then asks pacman (official repos) and the AUR (RPC) about every name.
  - not found anywhere -> error (the installer would skip it, or fail)
  - listed as a repo package but only in the AUR -> warning (`pacman -S` would fail; CachyOS repos can have more)
  - listed as AUR but also in the repos -> fine
Names that only exist in the CachyOS repos (not in an Arch container) go in tools/packages-cachyos-only.txt.

Needs network; CI runs it in an archlinux container (pacman -Sy first). Without pacman the repo check is skipped.
  python3 tools/check_packages.py            exit 1 if a package does not exist
"""
import json
import os
import shutil
import subprocess
import sys
import urllib.parse
import urllib.request

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

# Installed by install.sh with a literal name, not from a list file.
LITERAL = {
    "mesa": "pacman",
    "vulkan-virtio": "pacman",
}


def read_list(path):
    out = []
    with open(path) as f:
        for line in f:
            line = line.strip()
            if line and not line.startswith("#"):
                out.append(line)
    return out


def collect(root=ROOT):
    """{package: (source, where)} with source "pacman" or "aur"."""
    pk = {}
    for name in ("packages.txt", "packages-laptop.txt", "packages-cli.txt", "packages-btrfs.txt"):
        for p in read_list(os.path.join(root, "install", name)):
            pk.setdefault(p, ("pacman", name))
    for p in read_list(os.path.join(root, "install", "packages-aur-base.txt")):
        pk.setdefault(p, ("aur", "packages-aur-base.txt"))
    for row in read_list(os.path.join(root, "install", "apps.txt")):
        f = row.split("|")
        if len(f) < 7:
            continue
        for p in f[4].split():
            pk.setdefault(p, (f[3].strip(), "apps.txt (" + f[0] + ")"))
    for p, src in LITERAL.items():
        pk.setdefault(p, (src, "install.sh"))
    return pk


def check(pk, in_repo, in_aur, cachyos_only=()):
    """Returns (errors, warnings). in_repo / in_aur: functions name -> bool (None = unknown, not checked)."""
    errors, warnings = [], []
    for name in sorted(pk):
        source, where = pk[name]
        repo = in_repo(name)
        aur = in_aur(name) if repo is not True else None
        if repo is True:
            continue
        if aur is True:
            if source == "pacman" and repo is False and name not in cachyos_only:
                warnings.append("%s (%s): listed as an official package but only exists in the AUR" % (name, where))
            continue
        if repo is None and aur is None:
            continue
        if name in cachyos_only:
            continue
        if aur is False and repo is None and source == "aur":
            errors.append("%s (%s): not in the AUR" % (name, where))
        elif aur is False and repo is False:
            errors.append("%s (%s): not in the repositories or the AUR" % (name, where))
        elif aur is False and repo is None:
            warnings.append("%s (%s): not in the AUR (repositories were not checked)" % (name, where))
    return errors, warnings


def pacman_lookup():
    if not shutil.which("pacman"):
        return lambda name: None

    def has(name):
        r = subprocess.run(["pacman", "-Sp", "--print-format", "%n", name], capture_output=True, text=True)
        return r.returncode == 0

    return has


def aur_lookup(names):
    """One RPC request for all the names; a lookup function over the answer."""
    found = set()
    names = sorted(names)
    for i in range(0, len(names), 100):
        chunk = names[i:i + 100]
        url = "https://aur.archlinux.org/rpc/v5/info?" + "&".join("arg[]=" + urllib.parse.quote(n) for n in chunk)
        with urllib.request.urlopen(url, timeout=30) as r:
            data = json.load(r)
        for res in data.get("results", []):
            found.add(res["Name"])
            for p in res.get("Provides", []) or []:
                found.add(p.split("=")[0])
    return lambda name: name in found


def main():
    pk = collect()
    cachy = set(read_list(os.path.join(ROOT, "tools", "packages-cachyos-only.txt")))
    repo = pacman_lookup()
    if repo("pacman-definitely-not-a-package") is None:
        print("pacman not found: only the AUR is checked")
    # Only ask the AUR about what the repositories do not have.
    missing = {n for n in pk if repo(n) is not True}
    aur = aur_lookup(missing) if missing else (lambda n: False)
    errors, warnings = check(pk, repo, aur, cachy)
    for w in warnings:
        print("warning:", w)
    for e in errors:
        print("ERROR:", e)
    print("%d packages checked, %d errors, %d warnings" % (len(pk), len(errors), len(warnings)))
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
