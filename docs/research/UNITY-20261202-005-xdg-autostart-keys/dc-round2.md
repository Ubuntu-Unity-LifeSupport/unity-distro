# Design Challenger, round 2 (2026-12-20): REVISE

Round-1 findings 1, 2, 5 answered; 3, 4, 6, 8 partly. Required:

1. The gate is read from two files: the generator must read cinnamon-session's own session files
   (`cinnamon-session/sessions/*.session`, user config dir, then config dirs, then data dirs, first valid wins; a
   user's `unity.session` override without the key switches both sides off), take the names from `DesktopName`, and
   require both `X-Unity-AutostartBySystemd` and the new key. (`xsessions/unity.desktop` has
   `DesktopNames=Unity;Unity7;ubuntu;`, `unity.session` has `DesktopName=Unity:Unity7:ubuntu`.)
2. `run-systemd-session` runs `systemctl --user daemon-reload` before `dbus-update-activation-environment --systemd
   --all`, so both generators see the manager's earlier environment (the first login's, or the previous session's):
   import first, reload after, or fixed lists; test the first login after boot and a Unity login after a Cinnamon
   session in the same user manager.
3. `"" "Unity:Unity7:ubuntu"` also skips the unit under `ubuntu:GNOME` (measured): pass only the session's own first
   name; test `ubuntu:GNOME`.
4. Keep the four restart drop-ins: a user copy that drops the qualifying key leaves the entry with systemd.
5. Missing costs: an unknown or unparseable `AutostartCondition` or a missing GSettings schema means cinnamon-session
   never starts the entry; a kept `OnlyShowIn=GNOME` entry would start through cinnamon-session's GNOME fallback; a
   blacklisted kept entry starts nowhere; a kept entry in a phase before Application makes cinnamon-session wait up to
   30 s for registration (none today). The `gnome/autostart` clause starts nothing new today (only
   libcanberra-login-sound, `enabled=false`).
6. An upgrade inside a running session: after a daemon-reload the units are skipped while the old cinnamon-session
   keeps nothing, so a crashed nemo-desktop or onboard is not restarted until the next login; document it.
7. Generator robustness: GKeyFile/GDesktopAppInfo only (no GSettings, dconf, D-Bus), exit 0 on bad files, phase parsed
   as cinnamon-session does (unknown = Application; fcitx says `Applications`).
8. More tests: one launcher for every entry in `/etc/xdg/autostart` (cinnamon-session's debug decisions against the
   drop-ins); first login after boot and after a Cinnamon session; a user `unity.session` without the key;
   `ubuntu:GNOME`; an unknown condition and a missing schema; a user copy that drops the key (restart still works); a
   user copy with `Hidden=true` of a kept entry; a blacklisted kept entry; `Applications`; Delay with `+` or spaces; a
   crash of nemo-desktop after an in-session upgrade; a downgrade of cinnamon-session alone.
