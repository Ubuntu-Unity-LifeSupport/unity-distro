# UNITY-20261214-002: design options (draft for the DC)

## The problem in one paragraph

Two launchers start ibus-daemon at session start (README, "The two launch paths").
- im-config's Xsession hook runs `ibus-daemon --daemonize --xim`. That daemon starts its own panel, ibus-ui-gtk3,
  which shows the candidate window and runs in the session scope.
- unity-settings-daemon's keyboard plugin auto-starts the bus name `org.freedesktop.IBus`. When it gets there first,
  dbus-daemon activates `ibus-daemon --replace --panel disable --xim` in `dbus.service`.

One of the two exits, and which one survives depends on timing. If the activated daemon survives (L4), it runs with
`--panel disable`, outside the session scope. Nothing in a Unity session replaces the panel the way gnome-shell does.

## Existing fixes (subagent search 2026-12-15; two cited commits spot-checked by the owner)

- **gnome-settings-daemon** added the always-activate in 613f7965d15c (3.8, 2013). It removed it in 326ee9f9a102
  (2014-09-11, "keyboard: Remove input sources handling"), when gnome-shell took over starting ibus.
  unity-settings-daemon forked before that and still carries it.
- **im-config 1.1** (Debian, 2026-07) still starts ibus on every desktop except an exact "GNOME" match. It has no
  Unity handling.
- **ibus** D-Bus service file `Exec=... --replace --panel disable` is unchanged since 84c18f1d3825 (2016) through
  1.5.35. On unreleased main, 5e82535b09b3 (2026-10-28) ties `org.freedesktop.IBus.session.generic.service` to
  graphical-session.target. Nothing enables that unit for non-GNOME sessions.
- **Cinnamon** 3a1cae9fb0ce (2026-10-18) made its shell take over an im-config-started daemon at login with `-r`.
  That is the same race, solved in the shell.
- No Launchpad or Debian bug was found for the double start on Unity.

## Options

**I1: unity-settings-daemon does not auto-start ibus (recommended).**
- `maybe_start_ibus()` keeps `ibus_bus_new_async()` and its connected/disconnected handlers, but drops the
  `AUTO_START` name watch.
- im-config's daemon, with its panel and in the session scope, becomes the only launcher. This is what GNOME did
  upstream when it removed this code.
- The plugin connects when ibus appears, through IBusBus's own "connected" signal.
- Layer: our own package, which carries GNOME-3.8-era behaviour that upstream removed.
- Risks to measure:
  - (a) a user whose im-config mode is not ibus (none or fcitx5) but who has ibus input sources configured. Today the
    activation starts ibus anyway; after I1 it does not. This is arguably correct, since the user chose another IM.
  - (b) ibus-daemon dying mid-session. Today a later `maybe_start_ibus()` re-activates it, without a panel. After I1,
    `ibus restart` or a new login is needed.

**I2: im-config skips Unity (`DESKTOP_SETUP_IBUS="GNOME:Unity"`).**
- Rejected. The activated `--panel disable` daemon would become the only one, so Unity would have no candidate
  window.
- It is also a conffile in a package that is not ours, and im-config 1.x drops that variable.

**I3: a user unit for ibus tied to graphical-session.target, with both launchers turned off.**
- This is the direction ibus main takes (5e82535b09b3).
- It needs changes in three packages (im-config hook off for Unity, u-s-d, and a unit with the panel), and its
  environment differs from Xsession's.
- Larger than the problem. It is worth reconsidering when ibus 1.5.36 reaches the archive.

## Not covered yet

- **The leftover daemon in a closing session** (UNITY-20261212-020 U5CB9) is not reproduced: 0 in 14 cycles. I1
  removes one of the two daemons, so a "second" daemon that loses the race and lingers cannot exist afterwards. That
  is an inference until measured.
- **Whether the L4 outcome leaves the session without the ibus panel.** It is still to check with ibus-ui-gtk3's
  presence in such a session.
