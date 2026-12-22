# Design Challenger, round 3 (2026-12-20): APPROVE with conditions

Round-2 findings answered; round-2 finding 2 was wrong:

1. Generators run with the manager's `transient_environment` only (startup environment plus the environment
   generators' output; systemd v259 `manager.c` `build_generator_environment`). `dbus-update-activation-environment
   --systemd` sets the client environment, which generators never see (it survives a reload; it is serialized). So
   reordering `run-systemd-session` changes nothing a generator sees: leave the script unchanged.
2. The real gap: on target the generator sees `XDG_CONFIG_DIRS` unset (`/etc/xdg`) and `XDG_DATA_DIRS` from snapd's
   environment.d file; cinnamon-session runs with x11-common's `60x11-common_xdg_path` additions for
   `DESKTOP_SESSION=unity` (`/etc/xdg/xdg-unity`, `/usr/share/unity`). Nothing there today; a future
   `/etc/xdg/xdg-unity/autostart/X.desktop` with a Delay would start twice. The generator reads, per session, the
   directories x11-common adds for it (`/etc/xdg/xdg-<name>`, `/usr/share/<name>`), with a fixture test.
3. "No GNOME fallback" applies only to entries kept by the new rule; `X-systemd-skip` entries keep the fallback as
   today. No entry on target that starts through the fallback has a qualifying key. Unit cases: an `X-systemd-skip`
   entry with `OnlyShowIn=GNOME;` (started) and a kept Delay entry with `OnlyShowIn=GNOME;` (not started).

Optional: another session file whose DesktopName starts with `Unity` without the keys would have the units skipped and
nothing started (none exists; note it); a user override of `unity.session` changed mid-session counts from the next
reload; the drop-in's ExecCondition stacks with the unit's own (check both, and that the unit runs under `KDE` and
`ubuntu:GNOME` when its own condition holds); the downgrade test records what apt does with the dependency.

Conditions: items 1-3 in the README before code; `run-systemd-session` unchanged; the generator reads the same
directories as cinnamon-session, tested; the fallback rule scoped to newly kept entries, with the two unit cases.
