# UNITY-20261228-005: "Brightness & Lock" on unmodified Ubuntu 26.04

Facts for [LP #2192368](https://bugs.launchpad.net/bugs/2192368) and the Ubuntu Unity team's [issue 211](https://gitlab.com/ubuntu-unity/issue-tracker/-/work_items/211). Documentation only.
Machine: target-desktop-2, 2026-12-28, from the snapshot Clean-2, updated from Ubuntu's archive only (441 packages), cold start, our archive not added.
Versions: unity 7.7.1+26.04.20260306-0ubuntu3, unity-session 49.4, cinnamon-session 6.4.2-1, unity-settings-daemon 15.04.1+21.10.20220802-0ubuntu6, light-locker 1.8.0-3ubuntu4, lightdm 1.32.0-6ubuntu4.

## Answer

- **The lock by time does not work.** The session does not lock, whatever the panel says. light-locker is not running there (it aborts at the login). Whether a repaired light-locker alone would lock by time is NOT MEASURED: earlier versions of this card said that it is not the cause, which rested on reading only (corrected 2026-12-28).
- **The lock by key, menu and `loginctl` works.** Unity's own lock screen does it, and the password opens. light-locker aborts and takes no part.
- **Two changes together bring the lock by time back:** unity-settings-daemon offers its idle monitor under Muffin's name, and cinnamon-session takes the panel's value ("the pair" below).
- **The dark screen needs `SessionIsActive` as well** (issue 215, not our finding), and with it the computer also suspends by itself.
- **light-locker's two patches alone should not be offered for this.** They put a second locker beside Unity's. That they do not bring the lock by time back is by reading, NOT MEASURED: the row was void and is owed.

## Unmodified Ubuntu

| Row | Result | Runs |
|---|---|---|
| light-locker after the login | aborts: "session_id is not set, is /proc mounted with hidepid>0?" | 3 of 3 boots (one before the update, one with (b) installed) |
| Super+L, Ctrl+Alt+L, the menu's lock, `loginctl lock-session` | Unity's lock screen each time; one password opens | 4 each |
| panel's value 60 s (`org.gnome.desktop.session idle-delay`), Cinnamon's 900 s | 150 s: not locked | 1 |
| both at their defaults, 300 s and 900 s | 1002 s: not locked | 1 |
| Cinnamon's value 60 s (`org.cinnamon.desktop.session idle-delay`), the panel's 300 s | 122 s: not locked | 1 |

Nothing can be said about the screen in these rows: unity-settings-daemon saves no power in a virtual machine (`gsd_power_is_hardware_a_vm`), unless the kernel parameter `gnome.is_vm=0` overrides that. Rows with the parameter are named so in [rows.md](rows.md).

"Lock" was on and the lock delay 0 in all three; the session manager's presence stayed "available" (0) to the end. The settings were written with gsettings, to the keys the panel writes (panels/screen/cc-screen-panel.c).

## Summary of the rows

Panel at 60 s; number of runs in brackets. All screen and suspend cells with the kernel parameter `gnome.is_vm=0`; the suspend delay was set to 120 s for the row (Ubuntu's default, 1200 s, is read and was not waited out).

| State | Locks by key, menu, `loginctl` | Locks by time | Monitor off after a lock by key | Monitor off by time | Suspends by itself |
|---|---|---|---|---|---|
| unmodified Ubuntu | yes (4 each) | no: 150 s, 132 s | no, 60 s (1) | no, 132 s (1) | no, 270 s (1) |
| the pair | yes (3 each) | yes: seen by 70, 71, 74 s | no, 60 s (1) | no, 131 s (1) | no, 270 s (1) |
| the pair and `SessionIsActive` | yes (1 each) | yes: seen by 71, 72, 75, 79 s | yes, 14 and 22 s after the lock (2) | yes, by 71 and 74 s (2) | yes (1) |
| control: as the pair, without the idle monitor commits | Super+L (1) | no: 132 s, 156 s | no, 60 s (1) | no, 132 and 156 s (2) | not run |

The state was looked at every 3 s, so the times are upper bounds.

## One change at a time

| Change on top of unmodified Ubuntu | Lock by key, menu, `loginctl` | Lock by time |
|---|---|---|
| (b) cinnamon-session 6.4.2-1 with only the patch that adds `SessionIsActive` (test build) | as before, 1 run each | **no**: 101 s with either value at 60 s |
| (a) light-locker with only patches 0003 and 0004 (our old 1.8.0-3ubuntu4+unity2) | light-locker stays alive. Super+L and the menu: Unity's lock screen. Ctrl+Alt+L and `loginctl`: LightDM's login screen. One password each, 1 run each | not measured (the row was void) |

(a) leaves two lockers, and which one comes depends on the key. A second password was not seen.

## Why, by reading and from our records

1. The panel writes `org.gnome.desktop.session idle-delay`; Ubuntu's cinnamon-session reads `org.cinnamon.desktop.session idle-delay`.
2. cinnamon-session watches the idle time through `org.cinnamon.Muffin.IdleMonitor`. In a Unity session nobody owns that name, so the session never counts as idle; that is why the third row above fails too.
3. Unity locks, and unity-settings-daemon darkens the screen, only after the session counts as idle.

We repaired this in October: unity-settings-daemon +unity16 serves the name (UNITY-20261008-023), cinnamon-session +unity7 takes the panel's value (UNITY-20261013-016). Published and in use; measured then on our own stack.

**A warning about (b).** unity-settings-daemon does no idle handling at all while `SessionIsActive` is missing. With the property its idle handling starts, and Ubuntu's default there is to suspend after 1200 s on mains power
(`com.canonical.unity.settings-daemon.plugins.power sleep-inactive-ac-timeout`, read on the machine). We changed that default before we shipped the property (UNITY-20261002-003). Shown with the pair and a delay of 120 s, see the summary.

## The test packages of the pair (built for this, never published)

**cinnamon-session:** Ubuntu's 6.4.2-1 with one patch, the panel's idle value (`Take-the-idle-delay-from-the-Unity-Control-Center-in-a-Un.patch`). Its code is that of our commit `f1fed77`; the description has the later wording of `7393f0e`.

**unity-settings-daemon:** Ubuntu's 0ubuntu6 does not build from source in 26.04, so the base is our 0ubuntu7, which has only repairs of the build and the packaging.

| Commits (our repository) | What for |
|---|---|
| `dcd7ea9` | the time lock: the idle monitor also under `org.cinnamon.Muffin.IdleMonitor` |
| `90f5773`, `09f45d9` | repairs of the same monitor beside it; `dcd7ea9` is written on top of them |
| `8b8c6da`, `04963c7`, `32ba40e`, `82e9267` | its tests; the last ones also remove a race in the first |
| `4902530`..`216f054`, `cf8794e` | build and packaging only (the last: a virtual screen for the tests) |

A control is built as well: 0ubuntu7 without the idle monitor commits. It differs from the package of the pair by exactly `90f5773`, `09f45d9`, `8b8c6da`, `dcd7ea9`, `04963c7`, `32ba40e`, `82e9267` and the version. It stayed unlocked, 2 of 2, so these commits carry the result; the row does not tell which of the seven.

**Why 0ubuntu6 does not build:** `debian/rules:4: /usr/share/cdbs/1/rules/utils.mk: No such file or directory` (sbuild, 2026-12-28, with cdbs 0.4.182 from 26.04 installed). cdbs is still in the archive, but its package in 26.04 holds
only three rule files: buildcore.mk, buildvars.mk, debhelper.mk ([file list](https://packages.ubuntu.com/resolute/all/cdbs/filelist)). Known as [LP #2143760](https://bugs.launchpad.net/bugs/2143760), "Stop using cdbs"; repaired
in Ubuntu 26.10 (26.10.1ubuntu, by the coordinator's reading of its changelog).

## Ubuntu 26.10 and 27.04, on paper (2026-12-28; nothing built or run)

| Package | 26.10 | 27.04 | The fault there | Our change |
|---|---|---|---|---|
| unity-settings-daemon | 26.10.2ubuntu | 26.10.2ubuntu | yes: serves only `org.gnome.Mutter.IdleMonitor` | the four commits with their tests (seven in all) apply without offsets to `c443ed9`, the team's branch on Launchpad |
| cinnamon-session | 6.6.4-1 | 6.6.4-2, 6.8.1-1 proposed | yes: takes the idle time from `org.cinnamon.desktop.session` only; no `SessionIsActive` | the idle value patch applies to upstream 6.6.4 and 6.8.1, with offsets |
| cinnamon-desktop (the watching side) | 6.6.2-2 | 6.6.2-3, 6.8.4-1 proposed | asks `org.cinnamon.Muffin.IdleMonitor`, in 6.6.2, 6.8.0 and upstream's master | none needed |

So a new version repairs nothing here; the pair is needed there as well. The default to suspend after 1200 s on mains power is still in 26.10.2ubuntu.

## Earlier work by others

Aleksandr Gusarov (sanchox) reported the missing `SessionIsActive` to the team in November 2026: [issue 215](https://gitlab.com/ubuntu-unity/issue-tracker/-/issues/215), "Screen does not turn off when the screen locks
(cinnamon-session has no SessionIsActive)", with a repair for unity-settings-daemon that asks logind when the session manager has no such property (merge request 3 there). The author closed both on 12 and 13 November,
because proposals belong on Launchpad, and names the suspend after 20 minutes as well. We know the description from the public pages, not the code.

So that cause is not our finding. It is a different fault from the one here: issue 215 is a screen that stays on after a lock; LP #2192368 is a session that neither darkens nor locks by time, and (b) alone does not change that.

## The reporter's remark on gdm3

Not explained. In the code of Unity, unity-settings-daemon and cinnamon-session read for this I found nothing in the idle path that depends on the login manager. On those computers Unity was added to regular Ubuntu, so
the session started by gdm3 may have been GNOME's; that is a guess. Worth asking for: the output of `echo $XDG_CURRENT_DESKTOP` in the session where it works.

## Owed

- **First: light-locker alone, by time.** Unmodified Ubuntu with only light-locker replaced by 1.8.0-3ubuntu4+unity2 (patches 0003 and 0004): is it alive after the login, its settings, `xset q` at the start and later, the owner of org.gnome.ScreenSaver; the panel at 60 s and 150 s without input; the defaults for 1000 s or more; the X screen saver set by hand to 60 s. Locked or not, and by whom.
- "Lock when suspending" on unmodified Ubuntu.
- Real hardware: everything here is one virtual machine.

## Void

- (b), first start: the session was still the old one. Not counted.
- (a), first block: the keys came before Unity was ready. Repeated in the same session; the table has the repetition.
- (a), lock by time: the login screen of the row before was still up.
- The first screen rows of the baseline and the pair and the pair's first suspend row: without the kernel parameter unity-settings-daemon saves no power in a virtual machine.

Rows and logs: [rows.md](rows.md). The builder went down at 11:01Z; the long rows were driven by a script on the test machine itself and their logs end with DONE.
