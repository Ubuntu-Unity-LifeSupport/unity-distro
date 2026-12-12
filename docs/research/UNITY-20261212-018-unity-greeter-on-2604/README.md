# UNITY-20261212-018: unity-greeter on our 26.04 stack

Agent A, target `target-desktop`, 2026-12-12. Question: does unity-greeter, which the flavour replaced with
lightdm-gtk-greeter in 2024, work on our 26.04 stack today, and what would a return to it mean? Any change of the
default greeter is May's decision; this card gives the facts.

## Why the flavour dropped it (read-only sweep)

- LP #2081302 "Graphical crash loop on fresh installation", opened 2024-09-20 against an Ubuntu MATE 24.10 beta image.
  Ubuntu MATE closed it by switching back to slick-greeter (ubuntu-mate-settings 24.10.1), Ubuntu Unity by
  ubuntu-unity-meta 0.19 (2024-09-22: "Added lightdm-gtk-greeter to desktop. Removed unity-greeter from desktop."; the
  task note: "fixes this bug for Ubuntu Unity"). The lightdm task is Incomplete since 2025-02-28.
- The bug has no root cause, backtrace or crash file. Its only log (2024-10-08, MATE) is an arctica-greeter segfault
  right after "Connected to Application Indicator Service." (ayatana-indicator-application). lightdm and arctica-greeter
  had not changed between 24.04 and 24.10; glib, mesa and ayatana components had, which proves nothing.
- The Ubuntu Unity 24.10 notes describe "a move away from `unity-greeter` as a result of some bugs discovered only a
  short while before the release"; later notes (25.04, 26.04, 26.10) and meta 0.20-0.31 say nothing more.
- unity-greeter: no source change since (24.10.1, 25.04.1 are version-string bumps); 25.04.1-0ubuntu1 is still in
  resolute, 26.10 and later. No Launchpad report of a unity-greeter startup crash since 2024-09 was found (one open:
  #2084357 "Flashing 'Could not switch the monitor configuration'").

## Test on target (unity-greeter 25.04.1-0ubuntu1+unity1, live stack, NTP synchronised)

The greeter was switched for the test only: `/etc/lightdm/lightdm.conf` (read last by LightDM, `greeter-session=`)
set to `unity-greeter`, and for the boot test `50-autologin.conf` moved away; both restored afterwards and checked
by sha256 against copies taken before (`runs/revert.txt`, `runs/target-after.txt`). Password typed through VirtualBox
(`2020`, the test VM's password).

| step | result |
|---|---|
| lock with light-locker (`loginctl lock-session`) | LightDM starts unity-greeter on VT 8; it draws the Unity-style login (`shots/a1-lock-greeter.png`); one process, running 2 min, no crash file, no segfault in the journal (`runs/a1-lock-greeter.txt`) |
| unlock with logind, then logout from the session | the same greeter instance shown after the logout (`shots/a2-logout-greeter.png`, `runs/a2-unlock-logout.txt`) |
| cold boot with autologin off | one greeter start in this boot; it showed its window about 28 s after it started (the VM was slow right after boot, the process was in disk wait; the screen was black with a cursor until then); ran 8 min, its own screensaver blanked after 284 s and a key woke it (`shots/b1-boot-greeter.png`) |
| typed login at the greeter | session `unity` started, compiz up, greeter exited |
| lock, typed unlock at the greeter | unlocked, back on VT 7, greeter exited (`shots/c1-lock-greeter-typed.png`, `runs/c1-unlock-typed.txt`) |

No unity-greeter crash in any step. The crash file in `/var/crash` (unity-settings-daemon, SIGABRT, 18:11:45 UTC)
predates the test (it was written half a minute after a full-upgrade of the running session, before the LightDM
restart that began this series) and is unrelated to the greeter; reported separately.

## Differences users see (same VM, 1280x800)

- unity-greeter (`shots/a1-lock-greeter.png`): Unity-style panel and login box over the wallpaper, user list,
  session chooser behind the Ubuntu icon (sessions installed: unity, cinnamon, cinnamon2d, lightdm-xsession),
  indicators accessibility, keyboard layout, sound, clock, power. Its accessibility settings
  (`com.canonical.unity-greeter` screen-reader, onscreen-keyboard, high-contrast) exist; `xft-dpi` 96.
- lightdm-gtk-greeter (`shots/d1-gtk-greeter-lock.png`): a plain GTK dialog with a user drop-down, the layout shown as
  `ru_UA.utf8`, accessibility, date and clock, power; no sound indicator.

Not tested: HiDPI (no HiDPI display on the VM), the session chooser and the accessibility menu by interaction, real
GPUs.

## Assessment

On this VM unity-greeter works in every path a user meets (boot, login, lock and unlock, logout). The 2024 failure was
never explained, so this test does not show that it is gone everywhere; it may have depended on things a VM does not
have (GPU, timing). A return to unity-greeter would be a change of the flavour's default and needs testing on real
hardware first. LightDM's own `/etc/lightdm/lightdm.conf` names `lightdm-greeter`, the alternative that only
lightdm-gtk-greeter registers, so a switch for users would have to change that alternative or that file, not only
the snippets in `/usr/share/lightdm/lightdm.conf.d/`.
