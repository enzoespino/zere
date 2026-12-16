# Research: what other projects do, and what Zere could take

Written 2026-11-23 from the projects' public pages (READMEs, docs, release notes), not from a line-by-line
reading of their code. Licenses matter: Zere is GPL-3.0. Code from GPL-3.0 and MIT projects can be reused (keep
the notices); where the license is not confirmed below, take the idea only and write our own code.

## Projects looked at

| Project | License | What it is | Key technologies |
|---|---|---|---|
| [hyprmod](https://github.com/BlueManCZ/hyprmod) | GPL-3.0 | GTK4 settings app for Hyprland (live preview, Lua config) | Python, `hyprland-*` libs (parser, socket, schema, state, events), uv, ruff, pyright, pytest |
| [Omarchy](https://github.com/basecamp/omarchy) | MIT | DHH's Arch-based distro (Hyprland) | shell scripts `omarchy-*`, `colors.toml` + templates, timestamped migrations, snapshots |
| [DankMaterialShell](https://github.com/AvengeMedia/DankMaterialShell) | MIT | Quickshell shell for Hyprland, niri, Sway... | QML + Go backend (`dms` CLI, `dgop` monitor, `dsearch`), matugen, plugin registry |
| [Caelestia](https://github.com/caelestia-dots/shell) | not checked | Quickshell shell ("fluid, morphing") | QML + C++ services, Nix flake, clang-tidy, qmlformat/qmllint in CI |
| [Noctalia](https://github.com/noctalia-dev/noctalia-shell) | not checked | minimal Quickshell shell | QML; forked Quickshell (`noctalia-qs`, archived) for `ext-background-effect-v1` |
| [end-4 dots-hyprland](https://github.com/end-4/dots-hyprland) | GPL-3.0 | "illogical-impulse": large Quickshell shell | QML, Material 3 colors, overview with live previews, AI sidebar |
| Others ([It's FOSS list](https://itsfoss.com/best-hyprland-dotfiles/)) | various | HyDE (theme patcher), ML4W (settings app), JaKooLit (multi-distro installer), Colorshell (AGS/TypeScript) | Waybar, AGS/Astal, pywal16, Nix |

## Worth taking (ordered by value for effort)

1. **A quality gate that runs without Hyprland.** hyprmod's `CONTRIBUTING.md`/`AGENTS.md` demand ruff, type-check and
   tests before every push plus a written self-review checklist; Caelestia runs qmlformat, qmllint and clang-tidy in CI.
   Zere has nothing of this, and it is why QML mistakes only show up on the owner's PC. Add: `qmllint` (qt6-declarative),
   `qmlformat`, `shellcheck`, `luacheck`, `ruff` for `bin/*.py`, and `tests/` for the pure logic (OKLCH/palette code in
   `zere-theme`, the ICS parser, `zere-stats`). A GitHub Action or one `make check` runs all of it.
2. **A written contribution/AI-agent checklist (AGENTS.md).** hyprmod's list is directly reusable: no dead fields or
   branches, no duplicated literals, no one-line wrappers, no defensive code for states we cannot produce, comments
   only for the *why*, never read another module's private state. Omarchy ships `AGENTS.md`/`CLAUDE.md` and agent skills too.
3. **Timestamped migrations (Omarchy).** `migrations/<timestamp>.sh`, run by the updater, with "done" markers in
   `~/.local/state/…/migrations/`, each idempotent. Zere changes settings between versions (AI config removed in
   0.26, `qt6ct` → plasma-integration in 0.25); today that is manual. `zere upgrade` should run `zere migrate`.
4. **Theme pipeline hardening (Omarchy).** One palette, templates rendered into a staging folder, then swapped in
   (a failed render never leaves a half-themed desktop); a user template folder that wins over built-ins; user hook
   scripts `~/.config/zere/hooks/theme-set*` run after each change. Today `zere-theme` writes files in place.
   Also: Omarchy filters executable files (`*.lua`, terminal configs) out of third-party themes, which matters
   if Zere ever imports themes, because Hyprland runs our `theme.lua` with `dofile`.
5. **Settings that behave like hyprmod.** Own file only (we already do this: `settings.lua`), **Ctrl+Z undo**, a "pending
   changes" review, **named profiles** switchable from the CLI/keybind (`zere profile apply Gaming`: blur and animations
   off, another night temperature...). hyprmod's separate `hyprland-schema` (versioned catalog of every Hyprland option)
   is a good model for validating `hl.config` keys instead of discovering bad ones at runtime.
6. **Overview with live window previews (end-4, DMS).** The biggest feature Zere lacks: SUPER+TAB workspace/window
   overview using Quickshell's screencopy view. It fits the "≤4 windows per workspace" workflow well. Also end-4's
   `SUPER+/` cheat-sheet overlay (we only have Settings > Shortcuts).
7. **One persistent stats process instead of spawning one.** DMS uses a resident daemon (`dgop`) for CPU/RAM/GPU/
   temperatures; Zere starts `zere-stats` (Python) every 2-10 s. A single long-lived Process that prints a JSON line
   per tick costs less CPU and removes the start-up latency.
8. **Plugins pinned by commit (DMS).** `plugins.lock.json` pins exact git commits so a setup is reproducible on another
   machine. Only relevant when Zere gets plugins (see ROADMAP), but design it that way from the start, with the
   Omarchy rule of stripping executables from untrusted packages.
9. **Native blur for shell windows.** Noctalia forked Quickshell to speak `ext-background-effect-v1` (blur behind a
   surface without Hyprland layer rules). Their fork is archived, so check whether upstream Quickshell/Hyprland now
   support it before relying on our `layerrule` blur.
10. **Smaller ideas:** Caelestia's media toast, lyrics, lock-screen face unlock (Howdy), recorder that adopts
    recordings started elsewhere, per-monitor workspace options; end-4's "anti-flashbang" (dim bright windows at night)
    next to our night light; JaKooLit/ML4W installers show every command before running it (our `--dry-run` does).

## Hyprland 0.55 (the base Zere already uses)
Lua config, user-defined layouts, an improved scrolling layout and ICC profile support
([release notes](https://hypr.land/news/update55/), [Phoronix](https://phoronix.com/news/hyprland-0.55-wayland-comp),
[Linuxiac](https://linuxiac.com/hyprland-0-55-brings-lua-configs-and-user-defined-layouts/)). Worth testing for Zere:
a **user-defined layout** that enforces our window-per-workspace limit natively instead of `limits.lua`, and ICC profiles
per monitor for the 2-monitor desktop. Both need checking against the running compositor (hyprmod's rule: never assume
the Lua API; test with `hyprctl`).

## Zere's own weak spots (found while comparing)
- `SettingsWindowImpl.qml` is 2100 lines and `ShellState.qml` 890: split pages into `settings/pages/*.qml` and move
  state into smaller services (prefs, wallpaper, night light). The "label + chips" row is copy-pasted in several pages:
  make one `SettingsChoice` component.
- No tests and no linters (point 1). Only `bash -n` and `py_compile` run today.
- `compositor` and `shell` both read `theme.lua`/`theme.json`; one schema file would keep them in step.
- Some code is now orphaned (control panel without a shortcut, `ControlContent`/sections that only IPC opens).

## Suggested order
v0.29 quality gate + AGENTS.md → v0.30 migrations + theme staging/hooks → v0.31 stats daemon + settings split →
v0.32 overview → later: profiles/undo, plugins with lockfile.

## Decisions (2026-11-23)
- 7 (stats daemon): done.
- 9 (native blur, ext-background-effect-v1): Quickshell 0.3 has `BackgroundEffect.blurRegion`, but it only blurs behind Quickshell's own windows, not other apps, and Hyprland 0.55.x was not confirmed to implement the protocol (a user report says DMS flags it missing). Hyprland already blurs other windows through its own `decoration.blur` and layer/window rules, so nothing to gain now. Revisit when Hyprland lists the protocol.
- 4, 5, 6, 8: not wanted now. 3 (migrations): wanted only when a release changes saved settings.
