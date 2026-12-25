# Testing on target

`target` is agent A's throwaway desktop VM: Ubuntu Unity 26.04, user `mike`,
192.168.56.20, reachable as `ssh target`. Agent B's `target2`
(192.168.56.30, VM `target-desktop-2`, clean snapshot `Clean-2`) is the same
image; ownership is in `docs/TWO-AGENTS.md`.

## Snapshots

Rebuilt 2026-09-23. The old layout is gone.

```
Clean                         base: clean system + autologin + passwordless sudo
 └─ Clean-updated-2026-09-23  + all pending updates.  ROLL BACK TO THIS ONE
```

Since 2026-10-08 agent A's target tests against the published stack start
from the snapshot `Published-stack-2026-10-08`.

`Clean` is permanent and not to be touched. Note that its contents changed: the
original as-installed snapshot was deleted and `Clean-autologin` was renamed to
`Clean`, so the name is the same and the contents are not.

**Test on the updated snapshot, not on release state.** Two reasons: SRU
verification does not formally count on release state, and we have twice chased
ghosts on stale systems - the PCRE2 fix had existed for six months, and the
shutdown menu did not reproduce. All five known 26.04 bugs were described at
release, and some may have closed since.

The updated snapshot ages. When it falls behind: roll back to it, catch up on
updates, take a new one with a new date, and **delete the previous one** - a
long snapshot chain slows disk I/O.

**After an Ubuntu update that touches zeitgeist**, before anything else:
compare the `ExecStart=` of its packaged `zeitgeist.service` with the line
unity-session's drop-in repeats
(`/usr/lib/systemd/user/zeitgeist.service.d/50-unity-session-no-datahub.conf`).
A drop-in cannot add an argument, so ours would keep an old command line
for every user until our next release. `scripts/smoke.sh` prints the
comparison ("command lines replaced by drop-ins"); it must say `ok`.

**No automatic Ubuntu upgrades on the test machines.** `apt-daily.timer` and
`apt-daily-upgrade.timer` are disabled on target (since 2026-12-24) and on
target2. Ubuntu updates are installed on purpose, on both machines at the
same point. On 2026-12-24 unattended-upgrades had installed a glibc update on
target in the middle of a timed series; those rows were void. A snapshot that
is restored brings the timers back if it was taken before that date: check
with `systemctl is-enabled apt-daily.timer apt-daily-upgrade.timer`.

Autologin and passwordless sudo live in `Clean`, underneath the updates, so
every snapshot taken further down the chain inherits them. They never need
re-enabling after a rollback.

## Before and after every upgrade of ours

Every target test of a package of ours includes this comparison. About 90 s
after a login, before the upgrade and again after it and the next login:

```bash
scripts/smoke.sh target > before.txt   # then after.txt
diff before.txt after.txt
```

It lists who owns the session's bus names (notifications, screen saver,
session manager, indicators, Unity's own), the autostart units with their
state, and what the session manager started. A name that turns to "NO OWNER",
or an entry that turns to "skipped", needs an answer before the test passes:
who does this for the user now? On 2026-12-22 we published a change that left
the session without a notification daemon, because "not started" was read as
the expected result (UNITY-20261223-017).

## Times in test scripts

Never take a time with `date` and a width before `N` (`%3N`, `%6N`,
`+%T.%3N`, `+%s.%3N`). The `date` of our machines (uutils coreutils 0.10.0)
drops the leading zeros of the fraction there: 12:00:00.008 is printed as
12:00:00.822. One stamp in ten is wrong, by up to 0.9 s, and never looks
wrong (UNITY-20261224-003). Use plain `%N` (nine digits) or `%s.%N`,
`/usr/bin/gnudate`, python's `time.time()`, or the journal's own times
(`journalctl -o short-precise`). Write the raw value (epoch seconds, or the
monotonic clock) next to every time that is derived from it, so that a
figure can be computed again from the record.

Check with: `date -u -d @1798000000.008220 +%T.%3N` (right: `04:26:40.008`).

One time that looks wrong and is not: the `Date:` field of our repository's
Release and InRelease files is about five minutes earlier than the moment the
files were written and signed. The signer stamps it and sets it back by 300 s on
purpose (`signer/release-template.json`, `date_backdate_seconds`), because a
client whose clock runs slow refuses a Release dated in its future.
`Valid-Until` is counted from that date.

## Ubuntu's updates of our bases

Each package we carry is based on a version of the Ubuntu archive (ours
without the `+unityN` suffix). When Ubuntu publishes a newer version of that
source in `resolute-security` or `resolute-updates`, our package hides it
from our users until we rebase. To see whether that has happened:

```bash
scripts/security_base_check.py          # --all prints every source
```

It reads our served Packages index and the archive's public Sources indexes,
changes nothing and decides nothing. `MOVED` names a source whose base has
been overtaken, with the CVE tracker page, the Launchpad page and the
changelog of the newer upload; exit status 1. `PROPOSED` is a newer version
in `-proposed` only. `BY-HAND` is a source it cannot compare honestly (our
`+unity` is not at the end of the version, or the epochs differ), also with
exit status 1. Exit
status 2 means the answer is incomplete: an index could not be read, or was
not the file the archive's InRelease lists. The InRelease signature itself
is not checked, so this guards against a broken answer, not a forged one.

Run it by hand before each release round. A timer runs it once a day as
well (below). A `MOVED` line is reported to the coordinator the same day;
what the newer upload means for us is a task of its own. With `--debian` it also prints, as `DEBIAN-NEWER`, the
sources whose upstream version in Debian unstable is newer than our base's:
a hint to read Debian's changelog and security tracker, which matters most
where we carry upstream fixes ahead of Ubuntu. The script does not see
upstream releases that Debian has not packaged, and it only lists sources
that are not in the series.

Where we carry upstream's releases beyond our base (xorg-server),
`docs/apt/carried-upstream.json` says up to which upstream version and for
which version of ours that holds (`since`). `--debian` compares Debian with
that version: level is silent, Debian ahead is `DEBIAN-NEWER`. An entry is
believed only for the base it was written for. If its `since` is newer than
what we publish, if our base is no longer the base of `since` (after a
rebase the carried patches are checked again and the entry is written
anew), or if it names a source we do not publish, it is printed as
`STALE-CARRIED` and not used.

The daily run. `docs/apt/base-check.service` and `base-check.timer` are
systemd user units for the builder: once a day (06:00 UTC plus a random
delay, `Persistent=true`) they run

```bash
scripts/security_base_check.py --debian --alert
```

from the base checkout. `--alert` changes nothing either: every `MOVED`,
`BY-HAND`, `PROPOSED`, `DEBIAN-NEWER` and `STALE-CARRIED` row is raised
once as a coordinator alert (`scripts/alerts.py`, shown on every `taskctl`
run until acknowledged), keyed by source, state and the other side's
newest version, so a row is raised again only when that version changes
(a newer upload in `-proposed` on a source that is already `MOVED`
included). Three runs in a row that end with exit status 2, whether the
answer was incomplete or the script itself failed, raise
`base-check-failing`; runs by hand with `--alert` count too. An alert says
where to read; it judges nothing and starts nothing.

Check it: `systemctl --user list-timers base-check.timer`,
`journalctl --user -u base-check.service`. Disable:
`systemctl --user disable --now base-check.timer`. Install (once, by the
coordinator's word): copy the two units to `~/.config/systemd/user/`,
`systemctl --user daemon-reload`, `systemctl --user enable --now
base-check.timer`. `xorg-watch` (research/xorg-versioning) stays beside
it: it asks Launchpad every three hours for xorg-server uploads, pending
ones included, which the indexes do not show.

## Which packages run tests when they are built

Do not write "the build runs the tests" from habit: read it in the build log of that build (`dh_auto_test` and what
follows it) and say the count. State as of 2026-12-25, from the newest committed build log of each package
(`docs/research/UNITY-20261225-004-dash-lens-shortcuts-layout/raw/build-tests-scan.txt`):

- **Test results are in the log:** compiz (ctest, 1439), hud (6 programs), nux (4 programs), indicator-datetime
  (29), libcolumbus (18), gtk-nocsd, cinnamon-session (meson, 2), unity-settings-daemon (8 suites, 12 tests),
  light-locker (3), notify-osd (1), indicator-keyboard (one program, 12 cases).
- **No tests run, reason known:**
  - unity: `debian/rules` sets `-DENABLE_UNIT_TESTS=OFF`; `check-headless` then only prints a message. Unit tests
    are built and run in a chroot of their own (see the unit test records of UNITY-20261224-004 and
    UNITY-20261225-004).
  - indicator-sound: the suite is commented out in `CMakeLists.txt` since 0ubuntu7.
  - xorg-server: the server's own unit tests are not run (UNITY-20261224-006); the test step checks only that Xvfb starts.
- **`dh_auto_test` is called but the scan found no result line; what it runs was not established:**
  indicator-bluetooth, indicator-session, unity-gtk4-menu, calamares-settings-ubuntu.
- unity-control-center: `dh_auto_test || true`; in the scanned log `make check` ends with an error and the failure
  is ignored, so no test result is produced.
- **No `dh_auto_test` line in the log at all:** lightdm, libindicator, unity-session.

A test that runs at build may still not reach the changed code (indicator-keyboard's 12 cases start the service
without `--use-gtk`); say which test covers the change, or that none does.

## Before installing anything

```bash
ssh target 'touch ~/.dirty'
```

Restore your assigned disposable VM using `$vbox-recovery`, then verify it
yourself - the machine answers and the marker is gone:

```bash
ssh target 'ls ~/.dirty'
```

## Screenshots - your eyes on the desktop

No sudo and no extra packages needed; `gnome-screenshot` ships with the
desktop.

```bash
ssh target 'DISPLAY=:0 gnome-screenshot -f /tmp/shot.png'
scp target:/tmp/shot.png ~/shots/$(date +%F-%H%M).png
```

**Do not use `xwd -root` or `import -window root` for the desktop.** They read
the X11 root window, which under Compiz holds no wallpaper - you get a black
background with a perfectly good panel on top, which looks like a bug and is
not one. They are still fine for individual windows. See DECISIONS.md.

**X11 tools do not see what Compiz and Nux draw.** Unity's shell dialogs,
the Dash and the panel menus are painted by Compiz/Nux, not mapped as X
windows. `xwd` shows a black desktop; `xdotool search` does not find the
shutdown dialog even while it is on screen. Absence in `xdotool` or `xwininfo`
proves nothing - only a `gnome-screenshot` image does. This produced one
wrong conclusion already (#2 "persistent" on zero dialogs found, retracted).

Before reporting anything you saw only in a screenshot, ask May whether the
physical screen shows the same thing.

For the greeter rather than a logged-in session, run as the `lightdm` user with
its `XAUTHORITY`.

Save anything that documents a real change to `docs/screenshots/YYYY-MM-DD-*.png`.

## Driving the desktop from builder

`xdotool` on target turns the checklist into a script - no need to sit at the
machine:

```bash
xdotool key super          # Dash
xdotool key alt            # HUD
xdotool mousemove 1253 14 click 1   # session indicator
xdotool mousemove 1159 14 click 1   # sound indicator
```

Export `DISPLAY=:0` plus `DBUS_SESSION_BUS_ADDRESS` and `XDG_RUNTIME_DIR` taken
from `/proc/$(pgrep -x compiz)/environ`, or nothing will reach the session.

Write the script to a file on target and run it, rather than passing it inline.
`pkill -f <name>` run inline over ssh matches the ssh command's own command
line, which contains that name, and kills the shell running it.

## Powering target off from outside

**`VBoxManage controlvm acpipowerbutton` does not turn target off - but it is
not ignored either.** It opens a confirmation dialog, owned by
`cinnamon-session-quit`, and waits for someone to answer it. With nobody at the
screen the VM stays running indefinitely while `VBoxManage` reports success.
That once left a host-side wait loop spinning for over a day, poised to roll
target back at a random later moment.

The session is behind it, not the VM: `unity-settings-daemon` holds a blocking
logind inhibitor on `handle-power-key`, and its power-button action is
`interactive`. Designed desktop behaviour, not a bug.

To power off for a rollback, shut down from inside:

```bash
ssh target 'sudo -n systemctl poweroff'
```

## Getting file contents onto target intact

Send them **base64-encoded** and check the result with `cat -A`, not `cat`.

Quoting does not survive two shell parses, and a config written through nested
ssh can arrive as one line with literal `\n` in it. That happened to the
autologin config: `"[Seat:*]nautologin-user=mikenautologin-user-timeout=0n"`.
`cat` renders a broken file and a correct one identically; `cat -A` shows line
endings as `$` and makes the difference obvious.

A broken file caught late is worse than one caught early: had that config gone
into the base snapshot, autologin would have failed mysteriously after every
rollback and the search would have started at LightDM.

Two things a screenshot cannot answer, so ask May: whether the mouse cursor is
visible, and whether anything feels laggy.

## Measuring the global menu objectively

Do not judge the global menu by eye. Ask the registrar what is registered:

```bash
gdbus call --session --dest com.canonical.AppMenu.Registrar \
  --object-path /com/canonical/AppMenu/Registrar \
  --method com.canonical.AppMenu.Registrar.GetMenus
```

Baseline taken 2026-09-22 with `file-roller`, a GTK4 + libadwaita header bar application:

```
([(uint32 48234500, '', objectpath '/')],)
```

The window is registered, the service name is empty and the object path is `/`
- the plumbing is connected and there is no menu model behind it. A Layer B
patch succeeds when that entry carries a real service name and path.

## Reproducing the shutdown menu bug

The 26.04 note reads "shutdown/logout menu not working **after cancelling**".
The precondition is the whole bug; opening the menu once proves nothing.

1. session indicator -> "Выключение..."
2. cancel the dialog - it has no Cancel button, so either `Escape` or the close
   cross at its top left
3. open the session indicator again and try "Выключение..." or "Завершение
   сеанса"

Both cancel routes were tried on 2026-09-22 and the bug did not appear -
because that cancelled the wrong dialog. **Reproduced on 2026-09-23:** confirm
in Unity's dialog, then cancel the *second* dialog that cinnamon-session shows,
and "Выключение..." stops opening anything. See `research/shutdown-path/`.

**The restart variant restarts target.** Choose "Перезагрузить" (not
"Выключить") in Unity's dialog, cancel cinnamon-session's, then
"Выключение..." again: on an unfixed unity the machine restarts immediately.
Scripts that run it must write their logs under `~`, not `/tmp` - `/tmp` is
gone after the restart, and so is anything copied there. xdotool coordinates on
target (1280 wide): session indicator `1253 14`, "Выключение..." `1100 234`,
Unity dialog "Выключить" `717 448`, "Перезагрузить" `566 448`. The scripts are
in `docs/upstream/unity-stale-pending-action/` (evidence headers describe each
step).

The full, corrected list of six known 26.04 bugs with their release-note
workarounds is in `UNITY-DISTRO-HANDOFF.md` §2.

## Manual checklist

Run the whole list after any change to the shell, the session or the
indicators:

- [ ] log in through `unity-greeter`
- [ ] cursor is visible after login
- [ ] panel renders
- [ ] launcher renders and responds
- [ ] Dash opens
- [ ] global menu appears for a **GTK3** application - use `gedit`, `synaptic`,
      `gnome-terminal`, `pluma` or `caja`. Not the file manager: nautilus is
      GTK4 + libadwaita in 26.04, so it tests a path that is not there yet
- [ ] **GTK4 + libadwaita branch** (`nautilus`, `file-roller`,
      `gnome-text-editor`, `gnome-calculator`): the window carries
      `_GTK_MENUBAR_OBJECT_PATH` in `xprop`, the registrar query above lists it,
      the menu appears on hovering the panel, and its items are found by the HUD
- [ ] HUD opens on Alt
- [ ] indicators work: network, sound, session
- [ ] shutdown menu works, and the dialog appears exactly once
- [ ] wallpaper is drawn

Record what you saw in the task's card or evidence, not only what you fixed.
