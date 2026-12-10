#!/usr/bin/env bash
# Zere · installer. CachyOS only.
#
# Usage:  ./install/install.sh [--dry-run] [--profile vm|desktop|laptop] [--no-apps|--all-apps|--apps a,b,c] [--yes] [--with-steam] [--with-tailscale] [--with-video-wallpaper] [--with-login] [--with-greeter] [--autostart-tty]
#
#   --dry-run       show what would happen without touching anything
#   --profile       vm | desktop | laptop (default: desktop)
#   (apps)          with no app flag and a terminal, an interactive menu asks what to install
#   --all-apps      install every app listed in install/apps.txt
#   --apps a,b,c    install only those keys from install/apps.txt (e.g. zen,vscode,vesktop)
#   --no-apps       install no optional apps
#   --no-splash     do not install the Zere boot splash (Plymouth theme; replaces the distribution one by default)
#   --no-quiet-boot do not add the quiet-boot kernel parameters (by default they are added, with a backup of the bootloader config)
#   --yes           no questions: recommended apps only (the ones marked y in apps.txt)
#   --with-steam    install Steam (interactive: pacman asks you to pick drivers)
#   --with-tailscale  install Tailscale and enable tailscaled (bar indicator + dropdown)
#   --with-video-wallpaper  install mpv, ffmpeg and mpvpaper (AUR) for video / GIF wallpapers
#   --with-login    install greetd + tuigreet as the login screen (replaces the TTY login)
#   --with-greeter  install greetd + cage + Zere's own Quickshell greeter (this is the DEFAULT; replaces the TTY login)
#   --no-greeter    keep the TTY login (Hyprland then starts through the tty1 autostart)
#   --autostart-tty start Hyprland automatically after logging in on tty1 (used only when there is no greeter)
#   --no-autostart  do not set up the tty1 autostart
#
# What it does: check for CachyOS, update the system, install packages, link
# the config and create ~/.config/zere/config.lua. It does not touch login
# managers unless you pass --with-login or --with-greeter.
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=lib-omarchy.sh
. "$REPO/install/lib-omarchy.sh"
DRY=0
PROFILE="desktop"
APPS_MODE=""   # '' = ask (or recommended without a terminal) | all | none | list | recommended
APPS_LIST=""
YES=0
SPLASH=1   # Zere boot splash (Plymouth); --no-splash skips it
QUIET=1    # quiet boot is part of the setup; --no-quiet-boot skips it
STEAM=0
TAILSCALE=0
VIDEO=0
LOGIN=0
GREETER=1
AUTOSTART_TTY=1
AUTOSTART_EXPLICIT=0

while [[ $# -gt 0 ]]; do
  case "$1" in
    --dry-run) DRY=1 ;;
    --profile) PROFILE="${2:?missing profile}"; shift ;;
    --no-apps) APPS_MODE=none ;;
    --all-apps) APPS_MODE=all ;;
    --apps) APPS_MODE=list; APPS_LIST="${2:?missing app list}"; shift ;;
    --yes|-y) YES=1 ;;
    --quiet-boot) QUIET=1 ;;
    --no-quiet-boot) QUIET=0 ;;
    --no-splash) SPLASH=0 ;;
    --with-steam) STEAM=1 ;;
    --with-tailscale) TAILSCALE=1 ;;
    --with-video-wallpaper) VIDEO=1 ;;
    --with-login) LOGIN=1; GREETER=0 ;;
    --with-greeter) GREETER=1 ;;
    --no-greeter) GREETER=0 ;;
    --autostart-tty) AUTOSTART_TTY=1; AUTOSTART_EXPLICIT=1 ;;
    --no-autostart) AUTOSTART_TTY=0 ;;
    -h|--help) sed -n '2,29p' "${BASH_SOURCE[0]}"; exit 0 ;;
    *) echo "Unknown option: $1" >&2; exit 2 ;;
  esac
  shift
done

say()  { printf '\033[1;36m::\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m!!\033[0m %s\n' "$*" >&2; }
die()  { printf '\033[1;31mxx\033[0m %s\n' "$*" >&2; exit 1; }
run()  { if (( DRY )); then printf '[dry-run] %s\n' "$*"; else "$@"; fi; }
list() { grep -vE '^\s*(#|$)' "$1"; }

[[ $EUID -ne 0 ]] || die "Do not run this as root; it will use sudo when needed."
[[ "$PROFILE" =~ ^(vm|desktop|laptop)$ ]] || die "Invalid profile: $PROFILE"

# 1. CachyOS only
# Omarchy (installed on top of CachyOS) rewrites /etc/os-release to ID=omarchy,
# so /etc/os-release alone is not enough: any CachyOS sign counts (the id, the
# CachyOS kernel or settings package). ZERE_FORCE=1 skips the check.
. /etc/os-release
is_cachyos() {
  [[ "${ID:-}" == "cachyos" || " ${ID_LIKE:-} " == *" cachyos "* ]] && return 0
  [[ "$(uname -r)" == *cachyos* ]] && return 0
  pacman -Qq cachyos-settings >/dev/null 2>&1 && return 0
  pacman -Qq cachyos-keyring >/dev/null 2>&1 && return 0
  [[ -e /etc/cachyos-release ]] && return 0
  return 1
}
[[ "${ZERE_FORCE:-0}" == "1" ]] || is_cachyos || die "Zere only supports CachyOS (detected: ${ID:-unknown}). ZERE_FORCE=1 overrides this at your own risk."

# 2. Packages. -Syu syncs and upgrades the whole system at once: on Arch you
#    must never install against a stale package database (it gives 404s).
say "Installing base packages"
mapfile -t PKGS < <(list "$REPO/install/packages.txt")
if [[ "$PROFILE" == "vm" ]]; then
  PKGS+=(mesa vulkan-virtio)
fi
if [[ "$PROFILE" == "laptop" ]]; then
  mapfile -t LAPTOP_PKGS < <(list "$REPO/install/packages-laptop.txt")
  PKGS+=("${LAPTOP_PKGS[@]}")
fi
# Leave out what is already satisfied, including by a package that PROVIDES it
# (e.g. matugen-bin from the AUR satisfies "matugen" and conflicts with the repo
# package; --noconfirm would answer "no" to that conflict and abort the update).
if (( ! DRY )); then
  mapfile -t PKGS < <(pacman -T "${PKGS[@]}" || true)
fi
run sudo pacman -Syu --needed --noconfirm "${PKGS[@]}"

# 2a. AI: SUPER+A opens a terminal running the Gemini CLI (the command can be
# changed in Settings > General). Packaged in the repos when available, else npm.
if ! command -v gemini >/dev/null 2>&1; then
  say "Installing the Gemini CLI"
  if pacman -Si gemini-cli >/dev/null 2>&1; then
    run sudo pacman -S --needed --noconfirm gemini-cli
  elif command -v npm >/dev/null 2>&1; then
    run sudo npm install -g @google/gemini-cli || warn "Could not install the Gemini CLI; SUPER+A will not work until you do (npm i -g @google/gemini-cli)."
  else
    warn "No gemini-cli package and no npm: install the Gemini CLI yourself for SUPER+A."
  fi
fi

# 2b. Optional apps (install/apps.txt): everything, a chosen list, or an
#     interactive menu. Apps CachyOS or you already have are skipped.
declare -A APP_LABEL APP_SRC APP_PKG APP_DEF APP_DESC
APP_KEYS=()
while IFS='|' read -r key label src pkg def desc; do
  key="$(echo "$key" | xargs)"; [[ -n "$key" ]] || continue
  APP_KEYS+=("$key")
  APP_LABEL[$key]="$(echo "$label" | xargs)"
  APP_SRC[$key]="$(echo "$src" | xargs)"
  APP_PKG[$key]="$(echo "$pkg" | xargs)"
  APP_DEF[$key]="$(echo "$def" | xargs)"
  APP_DESC[$key]="$(echo "$desc" | xargs)"
done < <(list "$REPO/install/apps.txt")

app_installed() {  # first package of the entry is the marker
  local first="${APP_PKG[$1]%% *}"
  case "${APP_SRC[$1]}" in
    flatpak) local fl; fl="$(flatpak list --app --columns=application 2>/dev/null || true)"; grep -qx "$first" <<<"$fl" ;;
    *) pacman -Qq "$first" >/dev/null 2>&1 ;;
  esac
}

declare -A CHOSEN
if (( STEAM )); then CHOSEN[steam]=1; fi

choose_apps() {
  local mode="$APPS_MODE" k ans
  if [[ -z "$mode" ]]; then
    if (( YES )) || [[ ! -t 0 ]]; then
      mode=recommended
    else
      echo
      say "Optional apps"
      echo "  1) Recommended  (Zen, Bitwarden, Spotify, VS Code)"
      echo "  2) Everything   (all apps in install/apps.txt)"
      echo "  3) Let me choose one by one"
      echo "  4) None"
      read -r -p "Choose [1-4, default 1]: " ans
      case "${ans:-1}" in
        2) mode=all ;;
        3) mode=pick ;;
        4) mode=none ;;
        *) mode=recommended ;;
      esac
    fi
  fi
  case "$mode" in
    none) ;;
    all) for k in "${APP_KEYS[@]}"; do CHOSEN[$k]=1; done ;;
    recommended) for k in "${APP_KEYS[@]}"; do if [[ "${APP_DEF[$k]}" == y ]]; then CHOSEN[$k]=1; fi; done ;;
    list)
      local item
      for item in ${APPS_LIST//,/ }; do
        if [[ -n "${APP_LABEL[$item]:-}" ]]; then CHOSEN[$item]=1; else warn "Unknown app '$item' (see install/apps.txt)"; fi
      done ;;
    pick)
      echo
      for k in "${APP_KEYS[@]}"; do
        if app_installed "$k"; then
          echo "  - ${APP_LABEL[$k]}: already installed, skipping"
          continue
        fi
        local hint="y/N"; [[ "${APP_DEF[$k]}" == y ]] && hint="Y/n"
        read -r -p "  Install ${APP_LABEL[$k]} (${APP_DESC[$k]})? [$hint] " ans
        if [[ -z "$ans" ]]; then [[ "${APP_DEF[$k]}" == y ]] && CHOSEN[$k]=1
        elif [[ "$ans" =~ ^[yYsS] ]]; then CHOSEN[$k]=1; fi
      done ;;
  esac
}

install_apps() {
  local k aur_helper="" pac=() aur=() fp=()
  if command -v paru >/dev/null 2>&1; then aur_helper=paru
  elif command -v yay >/dev/null 2>&1; then aur_helper=yay; fi
  for k in "${APP_KEYS[@]}"; do
    [[ -n "${CHOSEN[$k]:-}" ]] || continue
    if app_installed "$k"; then say "${APP_LABEL[$k]}: already installed"; continue; fi
    case "${APP_SRC[$k]}" in
      pacman) pac+=(${APP_PKG[$k]}) ;;
      aur) aur+=(${APP_PKG[$k]}) ;;
      flatpak) fp+=(${APP_PKG[$k]}) ;;
      *) warn "${APP_LABEL[$k]}: unknown source '${APP_SRC[$k]}'" ;;
    esac
  done
  # One package at a time: a single wrong or unavailable name must not stop the rest.
  local p failed=()
  for p in "${pac[@]}"; do
    say "Installing $p"
    run sudo pacman -S --needed --noconfirm "$p" || failed+=("$p")
  done
  if (( ${#aur[@]} )); then
    if [[ -n "$aur_helper" ]]; then
      for p in "${aur[@]}"; do
        say "Installing $p from the AUR"
        run "$aur_helper" -S --needed --noconfirm "$p" || failed+=("$p")
      done
    else
      warn "No AUR helper (paru/yay) found. Install these yourself: ${aur[*]}"
    fi
  fi
  for p in "${fp[@]}"; do
    run flatpak install -y flathub "$p" || failed+=("$p")
  done
  if (( ${#failed[@]} )); then
    warn "Could not install: ${failed[*]}"
    warn "Check the name with:  paru -Ss <name>   then:  paru -S <package>"
  fi
}

if [[ "$APPS_MODE" != none ]] || (( STEAM )); then
  choose_apps
  install_apps
fi

# LazyVim: the official starter, only when there is no Neovim config yet (never overwrites yours).
if [[ -n "${CHOSEN[lazyvim]:-}" ]]; then
  nvim_dir="$HOME/.config/nvim"
  if [[ -e "$nvim_dir" || -L "$nvim_dir" ]]; then
    say "LazyVim: $nvim_dir already exists, left as it is."
  elif (( DRY )); then
    echo "[dry-run] git clone https://github.com/LazyVim/starter $nvim_dir"
  elif git clone --depth 1 https://github.com/LazyVim/starter "$nvim_dir" >/dev/null 2>&1; then
    rm -rf "$nvim_dir/.git"
    say "LazyVim starter installed in $nvim_dir (the first 'nvim' downloads the plugins)."
  else
    rm -rf "$nvim_dir"
    warn "Could not download the LazyVim starter. Later: git clone https://github.com/LazyVim/starter ~/.config/nvim && rm -rf ~/.config/nvim/.git"
  fi
fi

if (( VIDEO )); then
  say "Installing video wallpaper support"
  mapfile -t VIDEO_PKGS < <(list "$REPO/install/packages-video.txt")
  run sudo pacman -S --needed --noconfirm "${VIDEO_PKGS[@]}"
  # mpvpaper lives in the AUR: use an AUR helper if there is one.
  if command -v paru >/dev/null 2>&1; then
    run paru -S --needed --noconfirm mpvpaper
  elif command -v yay >/dev/null 2>&1; then
    run yay -S --needed --noconfirm mpvpaper
  else
    warn "No AUR helper found. Install mpvpaper yourself (for example: paru -S mpvpaper); video wallpapers need it."
  fi
fi

# 3. Config links (with a backup if something already exists)
link() {
  local src="$1" dst="$2"
  if [[ -L "$dst" && "$(readlink -f "$dst")" == "$(readlink -f "$src")" ]]; then
    return
  fi
  if [[ -e "$dst" || -L "$dst" ]]; then
    local bak="${dst}.bak.$(date +%Y%m%d%H%M%S)"
    warn "$dst already exists; backed up to $bak"
    run mv "$dst" "$bak"
  fi
  run mkdir -p "$(dirname "$dst")"
  run ln -s "$src" "$dst"
  say "Linked $dst -> $src"
}

link "$REPO/compositor" "$HOME/.config/hypr"
link "$REPO/shell" "$HOME/.config/quickshell/zere"

# The zere command line helper
run mkdir -p "$HOME/.local/bin"
run ln -sfn "$REPO/bin/zere" "$HOME/.local/bin/zere"
run ln -sfn "$REPO/bin/zere-theme" "$HOME/.local/bin/zere-theme"
run ln -sfn "$REPO/bin/zere-banner" "$HOME/.local/bin/zere-banner"
run ln -sfn "$REPO/bin/zere-thumbs" "$HOME/.local/bin/zere-thumbs"

# Terminal banner (fish): shown when a terminal opens. `zere banner off` disables it.
# CachyOS's own fish config prints fastfetch from its fish_greeting, and user config.fish runs
# after conf.d, so the override goes at the END of config.fish, in a managed block.
if [[ -d "$HOME/.config/fish" ]] || command -v fish >/dev/null 2>&1; then
  run mkdir -p "$HOME/.config/fish"
  if (( DRY )); then
    echo "[dry-run] update the zere block in $HOME/.config/fish/config.fish"
  else
    rm -f "$HOME/.config/fish/conf.d/zere-banner.fish"
    cf="$HOME/.config/fish/config.fish"
    touch "$cf"
    sed -i '/^# >>> zere banner/,/^# <<< zere banner/d' "$cf"
    cat >> "$cf" <<'FISH'
# >>> zere banner (managed by the Zere installer; `zere banner off` disables it)
if status is-interactive; and test -x $HOME/.local/bin/zere-banner
    functions -e fish_greeting
    function fish_greeting
        $HOME/.local/bin/zere-banner
    end
end
# <<< zere banner
FISH
    # `fuck` (thefuck): corrects the previous command. Its own managed block, so it can change on its own.
    sed -i '/^# >>> zere fuck/,/^# <<< zere fuck/d' "$cf"
    cat >> "$cf" <<'FISH'
# >>> zere fuck (managed by the Zere installer)
if status is-interactive; and type -q thefuck
    thefuck --alias | source
end
# <<< zere fuck
FISH
  fi
fi
case ":$PATH:" in
  *":$HOME/.local/bin:"*) ;;
  *) warn "~/.local/bin is not in your PATH; add it to use the 'zere' command." ;;
esac

# Remember where the repo is and the profile (used by 'zere update')
run mkdir -p "$HOME/.config/zere"
if (( DRY )); then
  echo "[dry-run] write $HOME/.config/zere/install.env (REPO=$REPO PROFILE=$PROFILE)"
else
  printf 'REPO=%q\nPROFILE=%q\n' "$REPO" "$PROFILE" > "$HOME/.config/zere/install.env"
fi

# 3b. System copy for the other users of this machine (see install/sync-system.sh)
chmod +x "$REPO/install/sync-system.sh" "$REPO/install/init-user.sh" 2>/dev/null || true
DRY="$DRY" "$REPO/install/sync-system.sh" "$PROFILE"

# 4. Working folders and script permissions
run mkdir -p "$HOME/.local/state/zere" "$HOME/Pictures/Wallpapers" "$HOME/Pictures/Screenshots"
run chmod +x "$REPO"/compositor/scripts/* "$REPO"/tools/*.sh "$REPO"/bin/zere "$REPO"/bin/zere-thumbs

# 4b. Bundled wallpapers (existing files are never overwritten)
for img in "$REPO"/wallpapers/*.jpg; do
  [[ -e "$img" ]] || continue
  dst="$HOME/Pictures/Wallpapers/$(basename "$img")"
  [[ -e "$dst" ]] || run cp "$img" "$dst"
done

# 5. User config (never overwritten)
USER_CFG="$HOME/.config/zere/config.lua"
if [[ ! -e "$USER_CFG" ]]; then
  run mkdir -p "$(dirname "$USER_CFG")"
  if (( DRY )); then
    echo "[dry-run] create $USER_CFG with profile = \"$PROFILE\""
  else
    sed "s/^  profile = \".*\",/  profile = \"$PROFILE\",/" "$REPO/config/user.example.lua" > "$USER_CFG"
  fi
  say "Created $USER_CFG"
fi

# 6. Services
run sudo systemctl enable --now NetworkManager.service
run sudo systemctl enable --now bluetooth.service
if (( TAILSCALE )); then
  run sudo pacman -S --needed --noconfirm tailscale
  run sudo systemctl enable --now tailscaled.service
  say "Tailscale: run 'sudo tailscale up' once, then 'sudo tailscale set --operator=\$USER' so the bar can toggle it."
fi
if [[ "$PROFILE" == "laptop" ]]; then
  run sudo systemctl enable --now upower.service
  run sudo systemctl enable --now power-profiles-daemon.service
fi

# Optional login screen (greetd + tuigreet). It replaces the TTY login.
if (( LOGIN )); then
  warn "--with-login: greetd will replace your current login method on the next boot."
  run sudo pacman -S --needed --noconfirm greetd greetd-tuigreet
  GREETD_CFG="/etc/greetd/config.toml"
  if [[ -e "$GREETD_CFG" ]]; then
    run sudo cp "$GREETD_CFG" "${GREETD_CFG}.bak.$(date +%Y%m%d%H%M%S)"
  fi
  GREETD_TOML='[terminal]
vt = 1

[default_session]
command = "tuigreet --cmd '"'"'uwsm start hyprland.desktop'"'"' --time --remember"
user = "greeter"
'
  if (( DRY )); then
    printf '[dry-run] write %s:\n%s' "$GREETD_CFG" "$GREETD_TOML"
  else
    printf '%s' "$GREETD_TOML" | sudo tee "$GREETD_CFG" >/dev/null
  fi
  # Only one display manager can own the seat: disable the others if present.
  for dm in sddm gdm lightdm ly; do
    if systemctl is-enabled "$dm.service" >/dev/null 2>&1; then
      warn "$dm.service is enabled; disabling it in favor of greetd."
      run sudo systemctl disable "$dm.service"
    fi
  done
  run sudo systemctl enable greetd.service
  say "greetd enabled: reboot to see the login screen."
fi

# Own login screen (greetd + cage + greeter/ in Quickshell): the default.
# --with-login installs the plain tuigreet instead; --no-greeter keeps the TTY
# login (with the tty1 autostart below). Logic lives in install/greeter.sh.
if (( GREETER )); then
  if (( LOGIN )); then
    die "Choose either --with-login or --with-greeter, not both."
  fi
  chmod +x "$REPO/install/greeter.sh" "$REPO/install/autostart.sh" 2>/dev/null || true
  DRY="$DRY" "$REPO/install/greeter.sh" on
fi

# Start Hyprland automatically after logging in on tty1 (default). Skipped when
# a greeter / login manager owns the login. It only edits shell startup files:
# the bootloader (Limine, rEFInd, GRUB...) is never touched, so a dual boot
# with Windows keeps working as before. Undo with: zere autostart off
if (( AUTOSTART_TTY )); then
  if (( GREETER || LOGIN )); then
    if (( AUTOSTART_EXPLICIT )); then warn "--autostart-tty is not needed together with a greeter; skipping."; fi
  elif (( DRY )); then
    echo "[dry-run] $REPO/install/autostart.sh on"
  else
    chmod +x "$REPO/install/autostart.sh"
    "$REPO/install/autostart.sh" on
  fi
fi

# Quiet boot (hides console text during boot): on by default, backup made, undo with `zere quiet-boot revert`.
if (( QUIET == 1 )); then
  if (( DRY )); then echo "[dry-run] $REPO/install/quiet-boot.sh apply"; else chmod +x "$REPO/install/quiet-boot.sh"; "$REPO/install/quiet-boot.sh" apply || warn "quiet boot not applied (see the message above)"; fi
fi

# Boot splash (Plymouth, the Zere eye) replaces the distribution's: on by default.
# Rebuilds the initramfs only when something changes; undo with `zere splash off`.
if (( SPLASH == 1 )); then
  if (( DRY )); then echo "[dry-run] $REPO/install/splash.sh on"; else chmod +x "$REPO/install/splash.sh"; "$REPO/install/splash.sh" on || warn "boot splash not applied (see the message above; retry with 'zere splash on')"; fi
fi

# Machine-local settings (silent when there is nothing to apply).
if (( ! DRY )); then "$REPO/bin/zere-theme" apply 2>/dev/null || true; fi
if (( ! DRY )); then bash "$REPO/install/local-import.sh" || true; fi

# Flush everything to disk: rebooting right after the install must not leave empty files (btrfs delays writes).
if (( ! DRY )); then say "Flushing data to disk (sync)"; sync; fi
if (( GREETER || LOGIN )); then say "Done. Reboot: the login screen appears and starts Hyprland."; else say "Done. Log out and back in on tty1 (or reboot): Hyprland starts by itself."; fi
echo "Manual start:  uwsm start hyprland.desktop"
echo
echo "Put your wallpapers in ~/Pictures/Wallpapers and pick them with SUPER+SHIFT+W."
