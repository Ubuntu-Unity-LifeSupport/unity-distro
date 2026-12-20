# UNITY-20261202-005 and UNITY-20261202-004: autostart keys the session loses

Draft. Two tasks with one cause, found in UNITY-20261017-001.

Since UNITY-20261017-001 (unity-session +unity3, cinnamon-session +unity11) the
entries in `/etc/xdg/autostart` and `~/.config/autostart` are started in the
Unity session by systemd's `systemd-xdg-autostart-generator` (cinnamon-session
starts only `X-systemd-skip=true` entries). The generator does not carry over
three keys our entries rely on:

- UNITY-20261202-005: `X-GNOME-Autostart-enabled=false` (the entry should not
  start) and `X-GNOME-Autostart-Delay=N` (start N seconds late);
- UNITY-20261202-004: `AutostartCondition=GSettings <schema> <key>` (start only
  while the key is true). The generator turns it into an `ExecCondition` on
  `/usr/libexec/gnome-systemd-autostart-condition`; that program is not
  installed, so the generator writes the unit without the condition ("skipped
  due to missing binary").

## Reproduction (target, live stack, systemd 259.9-0ubuntu0.1, gnome-session-bin 50.1-0ubuntu0.2)

Entries affected in the installed system:

| entry | key | effect in the session |
|---|---|---|
| notify-osd | `X-GNOME-Autostart-enabled=false` | started by its unit at login |
| onboard-autostart | `AutostartCondition=GSettings org.gnome.desktop.a11y.applications screen-keyboard-enabled` | onboard runs with the key false |
| a11y-profile-manager-indicator-autostart | `AutostartCondition=GSettings org.gnome.desktop.a11y always-show-universal-access-status` | the indicator runs and is shown with the key false |
| nemo-unity-autostart | `AutostartCondition=GSettings org.nemo.desktop show-desktop-icons`, `X-GNOME-Autostart-Delay=2` | nemo-desktop starts whatever the key; no delay |
| update-notifier, ubuntu-advantage-notification | `X-GNOME-Autostart-Delay=60` | started with the session (update-notifier at 06:02:41, graphical-session.target at 06:02:39) |
| print-applet | `X-GNOME-Autostart-Delay=30` | (its unit's condition is false in Unity) |
| indicator-application, unity-fallback-mount-helper | `AutostartCondition=GNOME3 unless-session gnome` | started (the condition is true in Unity, so no visible change) |
| libcanberra-login-sound (`/usr/share/gnome/autostart`) | `X-GNOME-Autostart-enabled=false`, GSettings condition | systemd does not read that directory |
| unity-indicator-appearance, uwidgets-runner | `X-GNOME-Autostart-Delay=2` | no delay |

The user's own path: Unity has no "Startup Applications" tool installed
(gnome-session-properties is not in 26.04; unity-tweak-tool has no autostart
page). A user who turns an entry off does so by a copy in
`~/.config/autostart`. Measured with `systemctl --user daemon-reload` and the
generated units:

- copy with `X-GNOME-Autostart-enabled=false` (update-notifier): the unit is
  generated from the user's copy (`SourcePath=~/.config/autostart/...`) with no
  condition; the entry would start at the next login;
- copy with `Hidden=true` (ubuntu-advantage-notification): no unit.

The settings behind the conditions are the other user path: turning off the
screen keyboard, the accessibility menu or desktop icons in the settings does
not stop the program from starting at the next login.

## Existing fixes and GNOME's handling (search 2026-12-20)

- `gnome-systemd-autostart-condition` has never been shipped: it was proposed
  in gnome-session MR !44 (2020) and closed unmerged on 2025-11-12; gnome-session
  issue #52 says GNOME will not use the systemd generator. No Debian or Ubuntu
  package has it (LP: #1915314 only lowered the generator's message). The
  generator looks the helper up by name in `$PATH`.
- systemd's generator (v259 and main) reads `TryExec`, `OnlyShowIn`,
  `NotShowIn`, `Hidden`, `AutostartCondition`, `X-KDE-autostart-condition`,
  `X-GNOME-Autostart-Phase` and `X-systemd-skip`; it has never read
  `X-GNOME-Autostart-enabled` or `X-GNOME-Autostart-Delay`. Since v250 a
  missing condition helper makes the unit run unconditionally. No newer
  systemd fixes it; no upstream report found for the two keys.
- GNOME 49 and later do not use the generator for autostart: gnome-session
  starts the entries itself and honours `X-GNOME-Autostart-enabled`; gnome-session
  50.1 ignores `AutostartCondition` and the delay.
- GNOME Tweaks turns a user's startup entry off by deleting the user's copy;
  the old Startup Applications tool wrote `X-GNOME-Autostart-enabled=false`
  (not in 26.04).
- cinnamon-session 6.4.2, our session manager, honours all three keys itself
  (`csm-autostart-app.c`): `X-GNOME-Autostart-enabled`, `X-GNOME-Autostart-Delay`,
  and `AutostartCondition` (GSettings, also following a change of the key during
  the session, and the GNOME3 forms).

So the gap is not fixed in a newer version of any component; the component
that already implements the keys is cinnamon-session.

## Options

- **A. cinnamon-session launches the entries systemd cannot represent**
  (cinnamon-session implements all three keys, with live reaction to a
  changed setting).
- **B. systemd keeps every entry**: a `gnome-systemd-autostart-condition` in
  `$PATH`, `ExecStartPre=sleep N` for the delay, an `ExecCondition` for
  `enabled=false`. It keeps UNITY-20261017-001's single launcher (cgroups,
  5 s stop timeouts, restart semantics), but cannot react to a setting changed
  during the session, and the sleep holds `xdg-desktop-autostart.target` open
  for 60 s.
- **C. Leave as is.**

Design Challenger round 1 (dc-round1.md): REVISE; A is the direction. Revision 1
below answers its findings.

## Design, revision 3 (option A)

Design Challenger rounds 1 and 2: REVISE (dc-round1.md, dc-round2.md);
round 3: APPROVE with conditions (dc-round3.md), which this revision carries out.

All selection logic in cinnamon-session, gated by a key in cinnamon-session's
own session file:

1. **One rule, in C.** `csm-autostart-skip.c` gets one function that decides,
   for an entry id, whether cinnamon-session keeps it. It takes the winning
   file as cinnamon-session takes it (user `autostart`,
   `$XDG_DATA_DIRS/gnome/autostart`, `$XDG_CONFIG_DIRS/autostart`; the first
   file that loads). Order: `X-GNOME-HiddenUnderSystemd=true` leaves it to
   systemd (unchanged); `X-systemd-skip=true` keeps it (unchanged); otherwise
   it is kept when the winning file has
   - any `AutostartCondition` (every form; `X-KDE-autostart-condition` stays
     with systemd);
   - `X-GNOME-Autostart-enabled` present and not true (GLib's reading);
   - `X-GNOME-Autostart-Delay` > 0 in the Application phase, both parsed as
     cinnamon-session parses them (`strtol`; an unknown phase, such as fcitx's
     `Applications`, counts as Application);
   - a location systemd does not read (`.../gnome/autostart`).
   A kept entry goes through cinnamon-session's own handling: not started when
   disabled, started after the delay, started and stopped with its condition.
   For entries kept by this new rule the GNOME fallback of OnlyShowIn is not
   applied (they use the session's names only, as systemd does for them
   today); `X-systemd-skip` entries keep the fallback, as today.
2. **The generator is built from the same source** and ships in
   cinnamon-session: `/usr/lib/systemd/user-generators/cinnamon-session-autostart-generator`.
   - It looks the session files up as cinnamon-session does
     (`cinnamon-session/sessions/*.session` in the user config dir, then the
     config dirs, then the data dirs; the first valid file of a name wins). A
     session counts only when its file sets both `X-Unity-AutostartBySystemd=true`
     and the new `X-Unity-AutostartKeepsGnomeKeys=true`; a user's override of
     `unity.session` without them switches the generator off for it, as it
     does cinnamon-session.
   - It reads the autostart directories as cinnamon-session sees them in
     that session: besides its own environment (the user manager's startup
     environment and the environment generators' output, the same for the
     life of the user manager), the directories x11-common's
     `60x11-common_xdg_path` adds for the session (`/etc/xdg/xdg-<name>` to the
     config dirs, `/usr/share/<name>` to the data dirs, `<name>` from the session
     file name).
   - For each such session it takes the first name of `DesktopName` (`Unity`)
     and, for each entry the shared function keeps, writes
     `app-<escaped id>@autostart.service.d/60-cinnamon-session-keeps.conf`
     with `ExecCondition=/usr/lib/systemd/systemd-xdg-autostart-condition "" "Unity"`.
     Only that first name, so `ubuntu:GNOME` is not matched.
   - It uses GKeyFile and GDesktopAppInfo only (no GSettings, dconf or
     D-Bus: it runs while the manager is in daemon-reload), skips unreadable
     files, always exits 0, does not read the xdg generator's output, and
     escapes unit names as systemd does.
3. **Gating.** cinnamon-session applies the rule only when the running
   session's file sets both keys. unity-session sets the new key in
   `unity.session` and depends on the cinnamon-session version that has the
   rule. Rule and generator ship, upgrade and downgrade together; an old
   `unity.session` or a downgraded cinnamon-session gives today's behaviour.
4. **The environment the generators see.** Generators get the user manager's
   `transient_environment` only; what `dbus-update-activation-environment`
   imports at login is not part of it (dc-round3.md). `run-systemd-session` is
   therefore not changed; item 2 makes the generator's directory list match
   cinnamon-session's instead.
5. **unity-session keeps its four restart drop-ins** (AUTORESTART): a user
   copy that drops the qualifying key leaves the entry with systemd, where it
   still needs `Restart=`; in Unity the drop-in's condition skips the unit, so
   they cost nothing.

Accepted costs, measured or stated:
- the moved programs run in `unity-session.service`'s cgroup with its stop
  timeout instead of `app.slice` units with 5 s; logout is timed with them running;
- nemo-desktop is an XSMP client again, as before UNITY-20261017-001;
- cinnamon-session restarts `X-GNOME-AutoRestart` apps on any exit, as before
  UNITY-20261017-001;
- the delay-only entries (unity-indicator-appearance, uwidgets-runner,
  update-notifier, ubuntu-advantage-notification) move for the delay alone,
  for one simple rule;
- an unknown or unparseable `AutostartCondition`, or a GSettings condition
  whose schema is not installed, means the entry is not started (systemd starts
  it today); none on target today;
- a kept entry whose name matches cinnamon-session's autostart blacklist
  starts nowhere, as the blacklist intends; none on target today;
- a kept entry in a phase before Application makes cinnamon-session wait up
  to 30 s for it to register; none on target today;
- the `gnome/autostart` clause starts nothing new on target today (only
  libcanberra-login-sound, which is `enabled=false`);
- after an upgrade inside a running session, the next daemon-reload skips the
  units while the running (old) cinnamon-session keeps nothing: a crashed
  nemo-desktop or onboard is not restarted until the next login; likewise a
  user's change of `unity.session` counts from the next reload or login;
- another session file whose `DesktopName` starts with `Unity` but lacks the
  keys would have the units skipped and nothing started; none exists.
- the generator looks a user copy's `TryExec` up in the user manager's
  `PATH`, cinnamon-session in the session's: a program only in
  `~/.local/bin` or `/snap/bin` can make them pick different files;
- an entry with `Hidden` written as `yes`, `on` or `t` (systemd reads it as
  hidden, GLib does not) stays with systemd, which makes no unit: not started,
  as before; `X-systemd-skip=yes` with a qualifying key is started once by
  cinnamon-session (systemd skips it), which is what its author asks for.

Overlap: unity-session's early light-locker launcher (+unity11) checks
light-locker's autostart entry itself (`autostart-check`, reading `Hidden` and
`X-GNOME-Autostart-enabled` as cinnamon-session does); light-locker's entry is
`X-systemd-skip` and is not changed.

## Tests (before the code is accepted)

- Unit: the shared function and the generator's output over one set of
  desktop files: overrides in the user dir and in `gnome/autostart`; `Hidden`
  and `X-systemd-skip` as `yes` and `true`; `enabled=False`, `enabled=true`;
  `Delay=0`, `Delay=abc`, `Delay=+5`, `Delay= 5`, Delay with another phase and
  with `Applications`; every condition form, an unknown one and a missing
  schema; a missing `TryExec` in a user copy; `HiddenUnderSystemd`; a user
  `unity.session` without the key; names with `-`, `@`, `+`, a space, a
  leading `.`, non-ASCII, against `systemd-escape`.
- Target: for every entry in the autostart directories, exactly one launcher
  (cinnamon-session's debug decisions against the drop-ins); for the table's
  entries `systemctl --user cat` shows the drop-in and the unit is skipped in
  Unity; the condition helper under `KDE` and `ubuntu:GNOME` passes.
- Directories: a fixture entry in `/etc/xdg/xdg-unity/autostart` with a Delay
  over the `/etc/xdg/autostart` one: cinnamon-session's decision and the
  drop-in agree (one launcher); the same for a `unity.session` override in
  `/etc/xdg/xdg-unity`. The first login after boot.
- Fallback: an `X-systemd-skip` entry with `OnlyShowIn=GNOME;` is started; a
  kept Delay entry with `OnlyShowIn=GNOME;` is not.
- Conditions stack: `systemctl --user cat` shows the unit's own condition and
  the drop-in's; under `KDE` and `ubuntu:GNOME` the unit starts when its own
  condition holds.
- User path: a user copy of update-notifier with `enabled=false` (not started),
  with `enabled=true` (started once); a user copy that drops the qualifying key
  (stays with systemd, restart works); a user copy with `Hidden=true` of a kept
  entry (starts nowhere); a blacklisted kept entry.
- Settings switched during the session and across a login: screen keyboard,
  accessibility menu, desktop icons.
- Delays against `graphical-session.target`: update-notifier and
  ubuntu-advantage-notification 60 s, nemo-desktop 2 s.
- Logout with onboard, nemo-desktop and update-notifier running (timed,
  nothing left, XSMP clients against the pre-UNITY-20261017-001 baseline); a
  logout within 60 s of login.
- Upgrade inside a running session (no second instance after
  `systemctl --user daemon-reload`; nemo-desktop killed afterwards: outcome
  recorded), the first login after it, a downgrade of cinnamon-session alone (what apt
  does with unity-session's dependency recorded).

## Layer

cinnamon-session (rule, generator, session-key handling) and unity-session
(the key in `unity.session`, the dependency).
