# Sourced by install.sh, greeter.sh, splash.sh and `zere update` / `zere upgrade`.
# Omarchy installs a pacman hook that refuses direct `pacman -Syu` ("Woah partner...")
# unless OMARCHY_ALLOW_DIRECT_PACMAN=1 is set. While Omarchy's hook is still on the
# system, every `sudo pacman` / `paru` run by Zere carries that variable.
if ls /usr/share/libalpm/hooks/*omarchy* /etc/pacman.d/hooks/*omarchy* >/dev/null 2>&1 || pacman -Qq omarchy >/dev/null 2>&1; then
  sudo() {
    if [[ "${1:-}" == pacman ]]; then
      command sudo env OMARCHY_ALLOW_DIRECT_PACMAN=1 "$@"
    else
      command sudo "$@"
    fi
  }
  export -f sudo
  export OMARCHY_ALLOW_DIRECT_PACMAN=1   # paru / yay run pacman through sudo themselves
fi
