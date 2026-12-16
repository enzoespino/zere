# Working on Zere

Personal project (GPL-3.0), no support. These rules keep the code from tangling: they are adapted from
[hyprmod](https://github.com/BlueManCZ/hyprmod)'s `CONTRIBUTING.md`, which is a good standard.

## Target
CachyOS only, Hyprland >= 0.55 (Lua config) and Quickshell 0.3.x. Do not assume the Hyprland Lua API: check it against
a running instance or the docs, and say plainly what was checked ("checked by lint/tests" or "not run, needs a real
session").

## Before every release or tarball
```
tools/check.sh        # same as: make check
```
Required: bash syntax, shellcheck (errors), Lua syntax, ruff, unit tests (`tests/`), `tools/qml_lint.py`.
Advisory: luacheck, qmllint. It also runs in GitHub Actions. Passing it does **not** prove the shell works:
Quickshell and Hyprland are not part of the checks, so every UI change must also be tried on a real session,
and the release note (`CHANGELOG.md`) says what was verified by hand and what was not.

New pure logic (color math, parsers, anything in `bin/*` that does not need a compositor) ships with a test in
`tests/`. QML pages do not need unit tests.

## Self-review checklist (read your own diff with these in mind)
- Dead fields, properties, params, branches, imports, files nobody references?
- The same literal or list written twice instead of derived from one source? The same "label + buttons" row pasted
  again instead of a component?
- One-line wrappers or getters that add nothing?
- Defensive `try`/`pcall`/fallback for a state our own code cannot produce? (Validate at real boundaries only: user
  input, files, the network, external commands, `hyprctl`.)
- Comments that restate the code? Comment the *why*.
- One module reading another module's private state instead of exposing a function or property?
- A workaround where the root cause could be fixed?
- Did I assume how Hyprland, Quickshell or a tool behaves? Check it on a running instance, in its docs or source,
  and say what was checked. Do not paper over a guess.

## Style
- Bash: `set -euo pipefail`, quote everything, no `eval`, build commands as arrays, `mktemp` for temp files.
- Python: standard library only for `bin/*`; ruff clean; line length is not enforced on old code (long tables).
- Lua (Hyprland config): every optional block goes through the logger (`zere.log`) so one bad option never
  breaks the whole config.
- QML: never name a property `on<Capital>…` (it collides with the signal handler); no `Behavior` in singletons;
  no `Component.onCompleted` on the `ShellRoot`; text that comes from outside (notifications, tracks, SSIDs, calendar
  titles) gets `textFormat: Text.PlainText`; no new network fetches of external images.
- No secrets, tokens, passwords or personal data in the repo, docs, logs or tarballs. Ever.

## Versions and releases
- `VERSION` holds the version; a tarball is `zere-v<VERSION>.tar.gz` and a name is never reused.
- Every change adds a line to `CHANGELOG.md` under its version.
- Do not mix a refactor, a feature and a bug fix in one release if it can be avoided.

## Where things live
`compositor/` Hyprland Lua config · `shell/` Quickshell QML · `bin/` the `zere*` commands · `install/` installers ·
`greeter/` login screen · `docs/` documentation · `tools/` maintenance scripts and the quality gate · `tests/`.
