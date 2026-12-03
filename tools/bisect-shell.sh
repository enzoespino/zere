#!/usr/bin/env bash
# Find what makes Quickshell crash at startup.
# It disables parts of shell/shell.qml (one module at a time, then the bar,
# then everything), starts the shell for a few seconds and reports whether it
# crashed. The original file is restored at the end.
#
# Usage:  ./tools/bisect-shell.sh
set -u
QML="$HOME/.config/quickshell/zere/shell.qml"
LOG="$(mktemp /tmp/zere-bisect.XXXXXX.log)"
mods=(Wallpaper Launcher Notifications Osd DropdownHost Session SettingsWindow WallpaperPicker ClipboardHistory)

[[ -f "$QML" ]] || { echo "Not found: $QML (is the shell installed?)" >&2; exit 1; }
echo "Testing the shell linked at: $(readlink -f "$(dirname "$QML")")"
cp "$QML" "$QML.orig"
trap 'mv -f "$QML.orig" "$QML"; pkill quickshell 2>/dev/null' EXIT

try() {
  pkill quickshell 2>/dev/null
  sleep 1
  timeout 12 quickshell -c zere >"$LOG" 2>&1
  if grep -q "crashed" "$LOG"; then echo "CRASH"; else echo "ok"; fi
}

echo "all modules:                $(try)"
for m in "${mods[@]}"; do
  cp "$QML.orig" "$QML"
  sed -i "s|^\([[:space:]]*\)$m {}|\1// $m {}|" "$QML"
  echo "without $m: $(try)"
done

# Bar only / nothing at all.
cp "$QML.orig" "$QML"
export ZERE_NO_BAR=1
echo "all modules, no bar:        $(try)"
for m in "${mods[@]}"; do
  sed -i "s|^\([[:space:]]*\)$m {}|\1// $m {}|" "$QML"
done
echo "no bar, no modules:         $(try)"
unset ZERE_NO_BAR
cp "$QML.orig" "$QML"
for m in "${mods[@]}"; do
  sed -i "s|^\([[:space:]]*\)$m {}|\1// $m {}|" "$QML"
done
echo "bar only (no modules):      $(try)"

echo
echo "--- end of the last crash report ---"
latest="$(ls -dt "$HOME"/.cache/quickshell/crashes/*/ 2>/dev/null | head -n 1)"
if [[ -n "$latest" ]]; then
  ls "$latest"
  tail -n 25 "$latest"/log.qslog 2>/dev/null
else
  echo "(no crash reports found)"
fi
