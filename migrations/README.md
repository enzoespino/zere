# Migrations

A migration is a small script that fixes something in **your saved configuration** when a new Zere version
changes how it is stored (a setting renamed, a file moved). It runs once, after `zere upgrade`, and never again.

- Name: `NNNN-short-description.sh` (numbers in order, e.g. `0001-rename-bar-option.sh`). Files starting with `_` are ignored.
- Run by `zere migrate`; `zere migrate status` lists done and pending. Done ones are recorded in
  `~/.local/state/zere/migrations.done`, and only after the script exits with 0.
- If one fails, the later ones do not run and the update still finishes; fix the cause and run `zere migrate` again.
- A script must be **idempotent** and safe on a fresh install (nothing to migrate is not an error), must touch only
  files under `~/.config/zere` or `~/.local/state/zere`, and must never delete anything the user wrote:
  make a `.bak` copy first.
- Environment: `ZERE_REPO` (the checkout) and `ZERE_PROFILE`.

Copy `_template.sh` to start one. Only add a migration when a release changes data a user already has.
