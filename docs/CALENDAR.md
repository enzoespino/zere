# Calendar (khal + vdirsyncer)

The bar shows your next event and the calendar dropdown can add events. Both use `khal`.
Zere does not sync by itself: `vdirsyncer` copies Google / iCloud / CalDAV calendars to local files.

1. `sudo pacman -S khal vdirsyncer`
2. `vdirsyncer` config (`~/.config/vdirsyncer/config`): one `caldav` storage per account
   (Google needs an OAuth `google_calendar` storage; iCloud needs an app-specific password).
   Then `vdirsyncer discover && vdirsyncer sync`.
3. `khal configure`, pointing at the synced folder, then `khal list` should show events.
4. Optional: `systemctl --user enable --now vdirsyncer.timer` if your setup ships a timer, or a cron/`zere autostart` entry running `vdirsyncer sync` every 15 min.

"Join" appears when the event location, URL or description holds a Meet / Zoom / Teams / Webex / Jitsi link.
