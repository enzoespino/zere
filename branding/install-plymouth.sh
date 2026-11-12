#!/usr/bin/env bash
set -euo pipefail
[[ $EUID -eq 0 ]] || exec sudo "$0" "$@"
here="$(dirname "$(readlink -f "$0")")"
rm -rf /usr/share/plymouth/themes/zere-k-ripples
cp -r "$here/plymouth/zere-k-ripples" /usr/share/plymouth/themes/zere-k-ripples
plymouth-set-default-theme -R zere-k-ripples
