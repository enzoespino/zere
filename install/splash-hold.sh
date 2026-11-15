#!/bin/sh
# Project Zere · keep the boot splash on screen for at least N seconds (counted from when Plymouth started).
# Run by plymouth-quit.service (drop-in written by `zere splash hold N`) right before the splash is closed:
# it waits only for the REMAINING time, so a boot that already lasted N seconds is not delayed at all.
# Never fails: any doubt (no plymouthd, bad value) means "do not wait".
hold="${1:-0}"
case "$hold" in ''|*[!0-9]*) exit 0 ;; esac
[ "$hold" -gt 0 ] && [ "$hold" -le 15 ] || exit 0
up="$(ps -o etimes= -C plymouthd 2>/dev/null | head -n 1 | tr -d ' ')"
case "$up" in ''|*[!0-9]*) exit 0 ;; esac
rest=$((hold - up))
[ "$rest" -gt 0 ] && sleep "$rest"
exit 0
