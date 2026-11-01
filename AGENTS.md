# AGENTS.md

Read `CONTRIBUTING.md` in full. Every section applies to AI-authored changes.

For an agent, the gate is **before reporting any code task as done**: run `tools/check.sh` and go through the
self-review checklist in `CONTRIBUTING.md`, even when the user will be the one to test it.

Artifacts typical of AI-written changes, to catch in your own output:
- Paragraph-length comments on trivial helpers; comments that say what instead of why.
- "Just in case" parameters, fields, branches or fallbacks with no current caller.
- Extra abstraction added because it feels clean, not because two things reuse it.
- Copy-pasting a UI row instead of using or creating a component.
- Claiming something works without saying how it was checked. In this repo most checks cannot run Quickshell or
  Hyprland: say plainly "checked by lint/tests" or "not run, needs a real session".

Project rules that are easy to forget:
- Never put secrets, credentials or personal data in any file of the repo or in a tarball.
- Never reuse a tarball name: bump `VERSION`, add the entry to `CHANGELOG.md`.
- The target is CachyOS only, Hyprland >= 0.55 (Lua config) and Quickshell 0.3.x.
- Do not assume the Hyprland Lua API: check against a running instance or the docs.
