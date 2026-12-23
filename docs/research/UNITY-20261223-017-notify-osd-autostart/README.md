# UNITY-20261223-017: Unity has notifications again

Package: notify-osd 0.9.35+20.04.20191129-3+unity2 (on the published
+unity1). Repairs a regression from our cinnamon-session 6.4.2-1+unity13 and
unity-session 49.4+unity13 (UNITY-20261202-005, -004), published 2026-12-22.

## Defect

With those two versions nothing starts notify-osd in the Unity session. The
session shows no notifications and no volume or brightness bubbles; a
program that sends a notification gets the error ServiceUnknown for
`org.freedesktop.Notifications`.

Debian's autostart entry `notify-osd.desktop` contains
`X-GNOME-Autostart-enabled=false`, and Debian does not ship a D-Bus service
file for the name. systemd's autostart generator ignores the key, so it used
to start notify-osd anyway. Since UNITY-20261202-005 the Unity session
follows the key. The record of that task lists "notify-osd: not started" as
the expected result; that it was the only thing that showed notifications was
missed.

## Change

A new autostart entry `notify-osd-unity.desktop`, for Unity only. systemd
starts it with the session's other programs. `TryExec` keeps it quiet when the
package was removed but not purged. Debian's entry and the program are
unchanged.

Not chosen: a D-Bus service file (it could start the daemon again while the
session ends); taking the key back in unity-session (the screen keyboard and
the accessibility indicator would start against their settings again);
changing Debian's entry (other desktops use it).

For users:

- Notifications are back from the next login after the upgrade. Those sent
  before that are lost.
- On an upgrade from the packages before 2026-12-22 the running notify-osd
  ends with the upgrade, and notifications are back from the next login too.
- To keep notify-osd off in Unity, copy `notify-osd-unity.desktop` to
  `~/.config/autostart` and add `Hidden=true`. A copy of `notify-osd.desktop`
  does not turn the new entry off.
- Not part of this change: notify-osd ends by itself after about 500
  notifications and is then not started again before the next login (read in
  the code; UNITY-20261223-018).

## Tests

On target with the published versions of our other packages; details in
gate/target-test.txt. Brightness bubbles could not be tested, the virtual
machine has no backlight; they use the same service.

A list of the session's bus names with their owners and of the autostart
units, taken before and after, differs in the owner of the notification
service and in the new unit. In the second one zeitgeist-datahub had also
failed, which happens after some logins without this package too.

## Publication

- Source: commit 01b7d1e on Ubuntu-Unity-LifeSupport/notify-osd branch
  a/UNITY-20261223-017, on the published +unity1 8bea43c.
- Build: build/ (chroot snapshot 20261218T000000Z).
- Repository: database backup
  `~/backups/UNITY-20261223-017-20261223T183834Z` (list sha256
  d5ef5dc90b0879e26f51fc243766f085d4f4efd4a70c772f6a7f3160ba5bd8de),
  snapshot `unity-resolute-20261223-017`. Against the live
  `unity-resolute-20261222-008` it adds notify-osd +unity2 and removes
  nothing (gate/snapshot-diff.txt). The files in the pool have the sha256
  values of the manifest (gate/pool-check.txt).
- Version check: SAFE (gate/version-safety.json).
