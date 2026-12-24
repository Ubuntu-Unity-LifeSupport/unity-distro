# UNITY-20261202-005 and UNITY-20261202-004: autostart keys the session loses

Two tasks with one cause, found in UNITY-20261017-001. Packages:
cinnamon-session 6.4.2-1+unity13 and unity-session 49.4+unity13.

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
     with systemd), except a `GNOME3 if-session`/`unless-session` condition
     that is true for the session: it starts the same with or without the
     condition, so it stays with systemd and starts with the other units
     (dc-patch2.md). Both sides decide it with cinnamon-session's own
     condition parser and the session name (cinnamon-session's loaded
     session, the generator's session file name);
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
- entries kept for a delay start at cinnamon-session's application phase plus
  their delay: measured on target, cinnamon-session starts about +2.8 s and
  reaches the application phase about +8.5 s after graphical-session.target,
  so a 2 s delay gives about +10.6 s (under systemd these started at about
  +0.9 s with the delay ignored), 60 s about +68 s;
- a session-conditional entry left to systemd starts unconditionally there
  only while `gnome-systemd-autostart-condition` is missing (it always has
  been); two sessions with both keys sharing a first desktop name but not a
  session name could disagree on an `if-session` entry (only unity.session
  exists).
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

## Builds

- cinnamon-session 6.4.2-1+unity13 from `f7c04b8` (patch
  `Keep-the-autostart-entries-whose-keys-systemd-s-generator.patch`):
  build-csm/, PASS; the package's meson test `autostart-skip` 9/9 in the build.
- unity-session 49.4+unity13 from `4be6ea4` (`X-Unity-AutostartKeepsGnomeKeys=true`
  in unity.session, Depends cinnamon-session >= 6.4.2-1+unity13):
  build-us/, PASS.

## Results on target (target/)

Each capture lists every autostart entry with its unit's state, the
processes running its program, who started them (cgroup) and when, relative
to graphical-session.target (`ascap.sh`).

| capture | packages | result |
|---|---|---|
| B1 cold boot | +unity12, +unity12 (live) | baseline |
| M1 cold boot | cinnamon-session +unity13, unity-session +unity12 | same launchers and units as B1, no drop-ins: the new cinnamon-session alone changes nothing |
| A2 cold boot | +unity13, +unity13 | see the table below |
| A4 password login after a logout | +unity13, +unity13 | as A2 |
| A5 cold boot after the in-session upgrade | +unity13, +unity13 | identical to A2 |

In the captures, a match in a `session-N.scope` (A3 pid 3083, A4 pid 6571, O1
pid 3168) is the capture's own ssh command, whose command line contains the
program names it searches for; the moved programs run in
`unity-session.service`, the units' in `app-*@autostart.service`.

A2 against B1:

| entry | B1 (systemd) | A2 |
|---|---|---|
| notify-osd (`enabled=false`) | started +0.8 s | not started |
| onboard (screen keyboard off) | started +0.8 s | not started |
| a11y-profile-manager-indicator (accessibility menu off) | started +0.7 s | not started |
| nemo-desktop (Delay 2, desktop icons on) | +0.8 s | cinnamon-session, +10.1 s |
| unity-indicator-appearance (Delay 2) | +0.9 s | cinnamon-session, +10.1 s |
| uwidgets-runner (Delay 2) | +0.9 s | cinnamon-session (runs and exits; +10.05 s in A5, A5-uwidgets-journal.txt) |
| update-notifier (Delay 60) | +0.9 s | cinnamon-session, +68.1 s |
| ubuntu-advantage-notification (Delay 60) | at once | kept by cinnamon-session (unit skipped); it exits at once without a trace, so its start time is not measured |
| indicator-application, unity-fallback-mount-helper (`GNOME3 unless-session gnome`) | +0.75 s | unchanged: systemd, +0.76 s and +0.81 s |
| every other entry | | identical to B1 |

- One launcher: no entry has processes under both its unit and
  cinnamon-session; 9 of the 10 drop-ins skip their unit
  (`ConditionResult=no`), the tenth (libcanberra-login-sound) has no unit,
  as systemd does not read its directory; and the condition still passes under KDE,
  `ubuntu:GNOME` and X-Cinnamon (S1-stacking.txt).
- XSMP clients: 5 (B1: 4); nemo-desktop is a client again, as before
  UNITY-20261017-001.
- Settings changed during the session (T1, T2): screen keyboard, accessibility
  menu and desktop icons each start and stop their program, one instance each
  time.
- The screen locker: one light-locker, the early start from Xsession.d; its
  autostart copy started by cinnamon-session exits as already running, as on
  +unity12. A lock through logind locks with light-locker (LockedHint and its
  GetActive true within 1 s) and unlocks with one password.
- Users' copies and fixtures (A3): `enabled=false` on update-notifier: not
  started; `enabled=true` on ubuntu-advantage-notification: started once by
  systemd; `Hidden=true` on nemo-unity-autostart: started nowhere; a copy of
  unity-indicator-appearance without its Delay: stays with systemd; a test
  entry overridden in `/etc/xdg/xdg-unity/autostart` with a delay: started
  once by cinnamon-session, its unit skipped; a blacklisted test entry with a
  delay: started nowhere (A3-fixtures.txt).
- Logout with onboard, nemo-desktop and update-notifier running (O1): the
  session ended 1.2 s after the request; none of them left (the one pid the
  file lists as left is in `session-10.scope`, see below).
- In-session upgrade from +unity12 (U1): after `daemon-reload` the running
  programs stay, no second instance; nemo-desktop killed in that window is not
  restarted until the next login (the documented cost).
- Downgrade of cinnamon-session alone (D1, simulated): apt removes
  unity-session and ubuntu-unity-desktop, so the two versions cannot mix.
- GNOME and Cinnamon sessions: not installed on target (no gnome-shell, no
  cinnamon); their session files carry neither key, so the rule and the
  generator are off for them (S2).

Observed, unchanged by this change: unity-indicator-appearance runs as a
wrapper process and the indicator (a python3 child). When the wrapper dies,
neither launcher starts it again: under systemd the unit stays active,
because `ExitType=cgroup` waits for the child still in the cgroup, so the
UNITY-20261017-001 restart drop-in does not fire (A3-restart.txt); under
cinnamon-session nothing is restarted either (A6-restart-csm.txt). In both
cases the indicator itself keeps running, reparented to the user manager.

## Notes of 2026-12-23 (UNITY-20261223-017)

- "notify-osd: not started" in the A2 table was a loss, not a success:
  nothing else shows notifications in the Unity session. notify-osd +unity2
  has an autostart entry of its own for Unity.
- The delay of 2 s should not be seen as missing desktop icons: nemo-desktop
  starts about when compiz does, or earlier. +6.1 s against +4.9 s and +5.7 against
  +4.1 s after a logout and login, +13.0 against +19.9 s after a restart
  (seconds after graphical-session.target, process starts, not looked at on
  the screen).
- A visible change that was not announced: the accessibility icon is no
  longer in the panel, because its setting is off by default and is followed
  now. System Settings, Universal Access, tab "Profiles", "Show the
  accessibility profiles indicator" brings it back within seconds, and takes
  it away again (clicked on target, 2026-12-23).
- The other moved entries were looked at again on 2026-12-23 with a trace of
  program starts across one login: uwidgets-runner, unity-indicator-appearance
  and nemo-desktop start together, update-notifier and
  ubuntu-advantage-notification about 62 s after the session. No further loss
  found.

## Layer

cinnamon-session (rule, generator, session-key handling) and unity-session
(the key in `unity.session`, the dependency).

The patch header, both changelog entries and the unity-session commit say
that the session manager starts the entries with `AutostartCondition`; the
exception for a session condition true for the session (dc-patch2.md) is
described here and in the code, not there.
