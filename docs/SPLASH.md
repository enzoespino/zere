# Boot splash

The splash is the eye animation (Plymouth theme `zere-k-ripples`). Everything here is per machine and reversible; the
same options are in Settings > Boot.

| Command | What it does |
| --- | --- |
| `zere splash on` / `off` | Install or remove the theme, rebuild the initramfs, add `splash` to the kernel command line. Run `on` again after updating Project Zere: the theme is copied INTO the initramfs, so a new theme only takes effect after a rebuild. |
| `zere splash hold N` / `hold off` | Keep the splash at least N seconds (1-15) from when it started. Only the missing time is waited, so a boot that already took N seconds is not delayed. |
| `zere splash retain on` / `off` | Leave the last picture on screen until the login screen draws, instead of showing the text console for a moment. Experimental (depends on the GPU driver); undo with `off`. |
| `zere splash status` | Plymouth, theme, initramfs, hold, retain and encryption state. |
| `zere splash doctor` | Writes `~/.local/state/zere/splash-report.txt`: what is inside the initramfs, the units, and a boot timeline. Send it when the splash does not show. |
| `zere splash nvidia-on` / `nvidia-off` | Load the NVIDIA modules in the initramfs so Plymouth has a display driver early (needed on many NVIDIA PCs). |
| `zere splash test` | Show the splash from a text console (Ctrl+Alt+F3) and print Plymouth's own log. |

## If the screen stays black

1. `zere splash status`: the theme must be in the initramfs and `splash` in the kernel command line.
2. `zere splash doctor` and read the report. "script inside the initramfs declares frames: 1" means the fixed script is
   in; 0 or "NOT FOUND" means run `zere splash on` again.
3. The first seconds after power-on (firmware, boot menu, kernel) are before Plymouth exists and cannot show it. Plymouth
   starts when the initramfs loads the graphics driver, usually 3-6 s after power-on on an NVIDIA PC.

The theme script is plain Plymouth script and cannot be run outside the boot. `tests/test_plymouth_script.py` checks the
mistake that once left it black: a list filled inside a function must be declared at the top level first.
