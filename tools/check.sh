#!/usr/bin/env bash
# Zere · quality gate. Run before every release (and before sending a tarball):
#   tools/check.sh          everything below; exit 1 if a REQUIRED check fails
#   make check              the same
#
# Required: bash syntax, shellcheck (errors), Lua syntax, ruff, unit tests, QML lint (tools/qml_lint.py).
# Advisory (printed, never fail): luacheck, qmllint. Tools that are not installed are skipped with a note,
# so this works in a bare checkout; CI installs them all.
set -uo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

FAIL=0
step() { printf '\n\033[1;36m== %s\033[0m\n' "$*"; }
ok()   { printf '\033[1;32m ok\033[0m  %s\n' "$*"; }
bad()  { printf '\033[1;31mFAIL\033[0m %s\n' "$*"; FAIL=1; }
note() { printf '\033[1;33m  - \033[0m %s\n' "$*"; }
have() { command -v "$1" >/dev/null 2>&1; }

SH=(bin/zere bin/zere-banner bin/zere-thumbs install/*.sh compositor/scripts/* tools/*.sh)
PY=(bin/zere-theme bin/zere-stats tools tests)

step "Shell syntax (bash -n)"
for f in "${SH[@]}"; do
  [[ -f $f ]] || continue
  head -n1 "$f" | grep -qE 'bash|/sh' || continue
  bash -n "$f" || bad "$f"
done
(( FAIL )) || ok "all scripts parse"

step "shellcheck (errors only)"
if have shellcheck; then
  # shellcheck disable=SC2046
  shellcheck -S error -x $(for f in "${SH[@]}"; do [[ -f $f ]] && head -n1 "$f" | grep -qE 'bash|/sh' && echo "$f"; done) && ok shellcheck || bad shellcheck
else note "shellcheck not installed (sudo pacman -S shellcheck)"; fi

step "Lua syntax"
LUAC=$(command -v luac || command -v luac5.4 || command -v luac5.5 || true)
if [[ -n $LUAC ]]; then
  for f in $(find compositor -name '*.lua'); do "$LUAC" -p "$f" || bad "$f"; done
  ok "lua files parse"
else note "luac not installed (sudo pacman -S lua)"; fi

step "luacheck (advisory)"
if have luacheck; then luacheck compositor --no-color --globals hl --no-max-line-length 2>&1 | tail -15 || true
else note "luacheck not installed"; fi

step "Python: ruff"
if have ruff; then ruff check "${PY[@]}" && ok ruff || bad ruff
else note "ruff not installed (sudo pacman -S ruff)"; fi

step "Unit tests"
TLOG="$(mktemp)"
python3 -W error -m unittest discover -s tests >"$TLOG" 2>&1 && ok "tests" || { cat "$TLOG"; bad tests; }
rm -f "$TLOG"

step "QML lint (tools/qml_lint.py)"
python3 -I tools/qml_lint.py && ok "qml_lint" || bad "qml_lint"

step "qmllint (advisory)"
QL=$(command -v qmllint6 || command -v qmllint || command -v /usr/lib/qt6/bin/qmllint || true)
if [[ -n $QL ]]; then "$QL" -W 0 $(find shell -name '*.qml') 2>&1 | grep -v "Warning: .*Quickshell\|Failed to import" | tail -20 || true
else note "qmllint not installed (qt6-declarative)"; fi

echo
(( FAIL )) && { printf '\033[1;31mChecks FAILED\033[0m\n'; exit 1; }
printf '\033[1;32mAll required checks passed\033[0m\n'
