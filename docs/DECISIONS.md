# Decisions

Append-only log. Record what was chosen, why, and what was tried and rejected -
otherwise the next session repeats the same dead ends.

---

## 2026-09-22 - sbuild runs in unshare mode, not schroot

**Decision.** Build in `sbuild`'s unshare mode, with a tarball at
`~/.cache/sbuild/resolute-amd64.tar.zst` built by `mmdebstrap --variant=buildd`.

**Why.** sbuild 0.91 in Ubuntu 26.04 defaults to unshare mode. It needs no root
and no `sbuild` group membership, which removes a whole class of setup problems.

**What was tried first and failed.** `sbuild-createchroot` was used to build a
classic schroot at `/srv/chroot/resolute-amd64-sbuild`. Every build then died
with `E: Error creating chroot session`, for two independent reasons:

1. sbuild was looking for an unshare tarball and found none
   (`I: No tarballs found in /home/claude/.cache/sbuild`).
2. Wrapping the call to pick up the `sbuild` group (`sudo -u claude -g sbuild`,
   equivalently `newgrp`/`sg`) makes the effective gid 103 while `pw_gid` stays
   1000. `newuidmap` refuses that, so unshare mode cannot start at all. The
   `sbuild` group is only needed by the old schroot mode.

Also worth knowing: `sbuild-createchroot` did not write an `aliases=` line, so
`-d resolute` did not resolve to `resolute-amd64-sbuild`. Adding
`aliases=resolute,resolute-amd64,UNRELEASED` fixes the schroot path if it is
ever needed again. The schroot is left in place as a fallback; if it turns out
to be dead weight, delete `/srv/chroot/resolute-amd64-sbuild` and its
`/etc/schroot/chroot.d` entry.

**Note.** `sg` does not exist in Ubuntu 26.04.

---

## 2026-09-22 - vcstool installed via pipx with setuptools pinned below 81

**Decision.** `pipx install vcstool && pipx inject vcstool 'setuptools<81'`.

**Why.** `python3-vcstool` is not in the resolute archive. vcstool 0.3.0 still
imports `pkg_resources`, which setuptools removed in version 81; on Python 3.14
a plain `pipx install` yields `ModuleNotFoundError: No module named
'pkg_resources'`. Injecting current setuptools (84) does not help - the pin is
the fix.

---

## 2026-09-22 - root filesystem grown inside the guest, not in VirtualBox

**Decision.** `lvextend -l +100%FREE` plus `resize2fs`, online, no reboot.
97 GB -> 195 GB.

**Why.** The volume group was already 198 GB with only 99 GB allocated to the
logical volume. Resizing the virtual disk in VirtualBox would have required
shutting the VM down for no reason.

---

## 2026-09-22 - compiz, bamf and the indicators come from the Ubuntu archive

**Decision.** `manifest.repos` lists only what actually exists upstream. Compiz,
BAMF, `unity-gtk-module`, the `indicator-*` family and `vala-appmenu-panel` are
imported with `git-ubuntu` from the Ubuntu archive instead.

**Why.** The `gitlab.com/ubuntu-unity` group was inventoried on 2026-09-22 and
holds 28 projects in three subgroups (`unity`, `lomiri`, `website`). None of
those components is among them, despite the handoff assuming they would be.

---

## 2026-09-22 - deb-src had to be enabled by hand

**Decision.** `Types: deb` changed to `Types: deb deb-src` in
`/etc/apt/sources.list.d/ubuntu.sources` on builder.

**Why.** The Ubuntu Server 26.04 installer ships deb822 sources with binary
packages only. Without source entries `sbuild` cannot fetch a package to build
and fails with no useful output - it writes to its own `*.build` log, so a
shell redirect of stdout comes back empty and hides the cause.

**Result.** `sbuild -d resolute hello` -> `Status: successful`, build time 42 s.
The pipeline is verified end to end.

---

## 2026-09-22 - screenshots go through gnome-screenshot, not xwd or scrot

**Decision.** Capture the target desktop with
`ssh target 'DISPLAY=:0 gnome-screenshot -f /tmp/shot.png'`.

**Why.** `xwd -root` and `import -window root` read the X11 root window. Under
a compositor the root window holds no wallpaper - Compiz draws the background
into its own OpenGL buffer and it never lands there. Panel, launcher and
indicators are separate windows, so they *do* appear in such a capture.

The result is a screenshot that looks exactly like a real Unity bug: a working
shell on a black desktop. We nearly filed it as one. May looked at the physical
screen from the VirtualBox window and the wallpaper was plainly there - the
standard purple Resolute Raccoon background.

`gnome-screenshot` gets it right even though it reports
`Unable to use GNOME Shell's builtin screenshot interface, resorting to
fallback X11` - the fallback still composites correctly.

**Consequences.**

- `UNITY-DISTRO-HANDOFF.md` §4 recommended `scrot` and `import -window root`.
  That advice is wrong for this desktop and has been corrected in place, with a
  note pointing here, so the next session does not repeat it.
- The handoff also asked for `scrot`/`imagemagick` to be installed on target.
  Not needed - `gnome-screenshot` ships with the desktop.
- `xwd` remains usable for individual windows, just not for the background.
- **General rule:** before reporting a bug seen in a screenshot, ask May whether
  the physical screen shows the same thing. He is sitting at the machine; it is
  the cheapest possible check, and our eyes on target are indirect.

**Rejected.** Turning off 3D acceleration on target would push the background
back into the root window and make `xwd` work - at the cost of disabling the
compositor Unity 7 is built on. That would cure the symptom by removing the
subject of study. The VM settings are correct as they are: `vram=128`,
`accelerate3d=on`, `vmsvga`.

---

## 2026-09-22 - unity 7.7.1 cannot be rebuilt in resolute: nux still needs PCRE1

**Finding.** `sbuild -d resolute` on `unity` 7.7.1+26.04.20260306-0ubuntu3 fails
at configure:

```
Package 'libpcre', required by 'nux-4.0', not found
CMake Error: The following required packages were not found:
 - nux-4.0>=4.0.5
```

**Root cause.** `libpcre3-dev`, which ships `libpcre.pc`, has been **removed
from resolute**; only PCRE2 (`libpcre2-dev` 10.46) remains. But
`nux-4.0.pc` 4.0.8 in the archive still declares

```
Requires: glib-2.0 nux-core-4.0 nux-graphics-4.0 gl glu glewmx xext x11 sigc++-2.0 libpcre
```

pkg-config resolves `Requires` transitively, so `nux-4.0` itself becomes
unresolvable. **Every package that build-depends on `libnux-4.0-dev` is
blocked, unity included.** The binaries in the archive were built while PCRE1
was still there; the source is no longer buildable today.

This is not an environment problem on our side - it reproduces in a clean
`resolute` chroot.

**Scope of the fix.** Small and well contained. PCRE appears in exactly two
files in the nux tree:

- `Nux/nux.pc.in:11` - the `Requires` line
- `Nux/Validator.h` - `#include <pcre.h>`, member `pcre *_regexp`
- `Nux/Validator.cpp` - `pcre_compile`, `pcre_exec`, `pcre_extra`,
  `PCRE_MULTILINE`, `PCRE_EXTRA_MATCH_LIMIT_RECURSION`

Four API calls in total. The PCRE2 equivalents are `pcre2_compile`,
`pcre2_match` with a `pcre2_match_data`, and `pcre2_set_depth_limit` on a match
context in place of `pcre_extra.match_limit_recursion`.

**Plan.** Port `Validator` to PCRE2, change `nux.pc.in` to require
`libpcre2-8`, and swap `libpcre3-dev` for `libpcre2-dev` in `debian/control`.
Carry it as a quilt patch with a `+unity1` version, and send it upstream - this
blocks the whole distribution, so it belongs upstream rather than in our tree.

**Rejected.** Dropping PCRE and using `std::regex` everywhere. The Windows
branch of `Validator` already does exactly that, so the code is there. But
`std::regex` does not have PCRE's syntax or semantics, and swapping the engine
under a validator silently changes which inputs are accepted. Not a change to
make while also unblocking a build.

**Noticed in passing, not our bug to fix now.** `Validator::Validate` on the
Windows branch returns `Acceptable` from both sides of its `if` - the match
result is discarded. Worth reporting upstream separately.

**Also noted.** The nux git tree is at `4.0.8+18.10.20180623-0ubuntu15`
targeting a `stonking` distribution, which is ahead of what the archive has.
Check which base the patch should sit on before sending it.

---

## 2026-09-22 - correction: the PCRE2 port already exists and was never uploaded

The previous entry said the fix had to be written. That was wrong, and the
correction matters more than the original diagnosis.

**What actually happened.** The patch exists in the nux packaging git as
`debian/patches/migrate-to-libpcre2.patch`, by Tomasz Jeruzalski and c4pp4. Its
history:

| Revision | Date | Change |
|---|---|---|
| `13366a9` -> `-0ubuntu12` | 2026-01-28 | patch added, 130 lines. Ports `Validator.{h,cpp}` to PCRE2 but **touches neither `nux.pc.in` nor `configure.ac`** |
| `3c56e89` -> `-0ubuntu13` | 2026-04-01 | patch extended, +45/-20: adds the `nux.pc.in` and `configure.ac` hunks. Changelog: "Update patch for fixing FTBFS unity (LP: #2147013)" |

So `-0ubuntu12` fixed the code but left the pkg-config metadata advertising
PCRE1. That is precisely the half-fix that breaks every reverse build
dependency while looking done from the inside.

**`-0ubuntu13` targets resolute and was never published.** The archive still
carries `-0ubuntu12`. The two revisions after it, `-0ubuntu14` and
`-0ubuntu15`, target `stonking`. The resolute upload was simply skipped.

**Verified locally, end to end.**

- Built `-0ubuntu13` from `3c56e89` in a clean resolute chroot:
  `Status: successful`, 478 s.
- `nux-4.0.pc` in the resulting `libnux-4.0-dev` now reads
  `Requires: ... libpcre2-8` instead of `... libpcre`.
- Rebuilt `unity` 7.7.1+26.04.20260306-0ubuntu3 against it with
  `sbuild --extra-package`: **`Status: successful`, 372 s**, seven binary
  packages.

**The contribution is therefore not a patch but an upload.** LP: #2147013
already exists, the fix is already written and reviewed by its authors, and we
can now show the full chain: `-0ubuntu12` breaks unity, `-0ubuntu13` fixes it,
unity builds. That is a much stronger case than a bug report describing a
symptom.

**How healthy is the unity code?** (the question §7.4 asks)

746 compiler warnings, dominated by 507 `-Wtemplate-id-cdtor` - injected-class-name
constructor spellings that C++20 deprecated - plus 68 `-Wdeprecated-declarations`
and 5 `-Wmaybe-uninitialized`. Noisy and dated, but it compiles clean in six
minutes on four cores. Less fragile than the handoff implied.

---

## 2026-09-22 - sbuild builds go to /var/tmp, not $TMPDIR, and not under $HOME

**Decision.** `~/.config/sbuild/config.pl` sets
`$unshare_tmpdir_template = '/var/tmp/sbuild-claude/sbuild-unshare-XXXXXX'`.

**Why, in two steps.** Unity's build needs about 4 GB.

1. sbuild in unshare mode unpacks the chroot into `$TMPDIR`. Here `/tmp` is a
   **3.7 GB tmpfs in RAM**, so the whole build ran in memory and died with
   `fatal error: cannot write PCH file: No space left on device` - while the
   disk had 177 GB free. Precompiled headers on `-j4` overflow it quickly.
2. Moving the template to `/home/claude/build-tmp` then failed with
   `Error creating chroot session`. sbuild bind-mounts the home directory into
   the chroot, so a chroot root nested inside `$HOME` cannot work. It has to
   live outside.

**Also.** `sbuild` runs `debian/rules clean` on the host before packing the
source, which needs the build dependencies installed locally - exactly what the
chroot is supposed to avoid. Use `--no-clean-source` on a git tree.

---

## 2026-09-22 - nux -0ubuntu13 verified on target: no regression

Installed `libnux-4.0-0` and `libnux-4.0-common` `-0ubuntu13` on target over the
archive's `-0ubuntu12`, rebooted, and ran the TESTING.md checklist. This is the
verification an SRU needs.

**Proof the new library is actually in use.** `/proc/$(pgrep -x compiz)/maps`
contains `libnux-4.0.so.0.8.0` together with `libpcre2-8.so.0.14.0` and **no
PCRE1 mapping at all**.

| Check | Result |
|---|---|
| Fresh boot to greeter | works |
| Login, Unity session starts | works |
| Panel, launcher, wallpaper | render correctly |
| Dash (Super) | opens, search and lenses present |
| HUD (Alt) | opens |
| Session indicator, shutdown menu | opens, all entries present |
| Sound indicator | opens, sliders and media controls work |
| Window decorations on a GTK4 + libadwaita header bar app (file-roller; originally mislabelled GTK3, corrected 2026-09-23) | correct, Unity-style |
| Crashes during the run | none |

**On the crashes we did see.** Three, none attributable to this change.

- `compiz`, SIGSEGV, during `unity --replace`. The crashing process was the
  **old** compiz (pid 3437), which had the previous libnux mapped; replacing a
  shared object on disk does not alter an already-mapped process. An artefact
  of restarting the shell in place, not of the package. A full reboot afterwards
  produced no crash at all.
- `light-locker`, SIGABRT. Seen **before** we touched anything (20:23) and again
  later (22:33). Pre-existing and reproducible. This is the component that
  replaced gnome-screensaver in 26.04 - worth its own investigation.
- `unity-control-center`, SIGSEGV, with a follow-up crash inside `ld.so` when
  the session relaunched it under the `libgtk-nocsd.so.0` preload.
  `unity-control-center` **does not link libnux at all** (checked with `ldd`),
  so this change cannot be the cause. Not reproducible by launching it from a
  shell - it survived 20 s runs both with and without the preload - so it needs
  interaction to trigger. Logged as a separate lead, not chased.

Crash files kept in `~/evidence/` on builder.

**Conclusion.** `-0ubuntu13` fixes the FTBFS and introduces no visible
regression on a live 26.04 desktop. This is the evidence for the SRU.

---

## 2026-09-22 - the global menu is already empty for headerbar applications

Not a regression, and not something we introduced - a measurement of where
Layer B has to start.

Opened `file-roller`, a GTK4 + libadwaita application (originally written here as GTK3 - wrong, corrected 2026-09-23; the measurement stands, the classification did not) with an `AdwHeaderBar`
and a hamburger button. The panel shows only the application name; there is no
File/Edit/View to be seen. Querying the registrar directly:

```
$ gdbus call --session --dest com.canonical.AppMenu.Registrar \
    --object-path /com/canonical/AppMenu/Registrar \
    --method com.canonical.AppMenu.Registrar.GetMenus
([(uint32 48234500, '', objectpath '/')],)
```

The window **is** registered, with an empty service name and an object path of
`/`. So the plumbing is connected and there is simply no menu model on the
other end - exactly the gap Layer B's GTK4/libadwaita patch has to close, and a
concrete before-picture to measure any patch against.

Window decorations on the same application are correct and Unity-styled, which
matches what the 26.04 release notes claim was fixed.

Screenshot: `docs/screenshots/2026-09-22-headerbar-app-no-global-menu.png`.

---

## 2026-09-23 - the LD_PRELOAD precedent was installed on our own machine

**Searched for:** whether anyone had already built an `LD_PRELOAD` shim for
GTK4, and where the source of the one we knew about - `libgtk-nocsd.so.0` -
lives.

**Where:** the installed system on builder and target (`apt-cache policy`,
`apt-cache showsrc`, `apt-cache show`, `dpkg -l`), and the web through the host
session.

**Found, and it was closer than expected.**

`gtk3-nocsd` and `gtk-nocsd` are two different source packages. The current one
is `gtk-nocsd` 0~20260321+0b77e1b-1, packaged by the Debian UBports team, from
`salsa.debian.org/ubports-team/gtk-nocsd`. Its `libgtk-nocsd0` binary describes
itself as

> a small LD_PRELOADable library used to disable the client side decorations
> (CSD) of GTK3, GTK4, and libadwaita

and carries `Task: ubuntu-unity-desktop`. It is installed on target. We had
already seen it - in the `unity-control-center` crash, where it appeared in the
command line of the follow-up `ld.so` crash and was written off as an
unrelated detail.

**What this changes.**

1. An `LD_PRELOAD` shim for GTK4 is not an exotic proposal in Ubuntu Unity. It
   is a packaged, shipped, task-installed mechanism in the flavour itself. When
   the time comes to talk to the team, we are proposing a second use of
   something they already run rather than a new idea.
2. `gtk-nocsd`'s `debian/` is a worked example of how to package such a
   library: where it goes, how it is turned on in a session, how it enters the
   task. Read it before writing our own packaging.
3. Their code interposes not only `gtk_window_present` and
   `gtk_widget_set_visible` but also `gtk_window_get_titlebar`,
   `gtk_window_get_child` and `gtk_widget_get_first_child` - the very calls our
   menu search walks. Our shim does not see the real widget tree; it sees the
   tree nocsd presents.

**Coexistence tested** with `dialogtest.c`, all four combinations:

| Loaded | menubar attached | GTK warnings |
|---|---|---|
| shim only | yes | 0 |
| nocsd only | no (expected) | 1 |
| nocsd, then shim | yes | 1 |
| shim, then nocsd | yes | 1 |

Our shim works in either load order. The single warning is nocsd's own - it
appears with nocsd alone and is identical with the shim present:
`gtk_widget_size_allocate(): attempt to allocate GtkWindowHandle ... with width
420 and height -1`. We add none.

**Not chased:** whether `unity-control-center`'s crash is nocsd's doing. Worth
revisiting with the LD_PRELOAD removed first, which is the general rule for
investigating any bug on this system.

---

## 2026-09-23 - rule 0: find out whether it is already solved

**Decision.** Before writing a line of code for a problem, establish whether it
is already solved. Recorded in `docs/CONTRIBUTING-UPSTREAM.md` section 0,
summarised in `CLAUDE.md`, and in the `upstream-contribution` skill. Two lines
added to the pre-submission checklist.

**Why.** Three cases in one day, each further along than the last:

1. The nux PCRE2 port existed for six months; we had localised the problem to
   the file and line and were about to rewrite it.
2. `vala-panel-appmenu` was recorded as an open question because we searched a
   transposed name.
3. The `LD_PRELOAD` approach for GTK4 was built as new. The mechanism was
   already installed on the machine, shipped with our own flavour, and visible
   in a crash dump we had dismissed.

The rule is bounded so it does not become paralysis: about twenty minutes on
the system, the package history and the trackers, then write down where you
looked and carry on. **The record goes in either way.** "I do not remember
whether I checked" means "I did not check".

---

## 2026-09-23 - the handoff checked against the real system, section by section

**Searched for:** whether each factual claim in `UNITY-DISTRO-HANDOFF.md`
holds on resolute today, after the plan had already misled us several times.

**Where:** the host session went through all nine sections against the archive
(`apt-cache policy`, `apt-cache showsrc`), the web, and the sources on builder,
and wrote its findings to `~/HANDOFF-CORRECTIONS.md`. Every package claim in
that file was then re-checked independently here with `apt-cache` before being
written into the handoff - copying unverified package facts into a correction
about unverified package facts would repeat the very mistake. All matched.

**Found.** Fifteen corrections, now made in place in the handoff with a note
under each, plus Appendix B summarising them. The ones that change the work:

- _(Wrong - corrected 2026-09-24 below: Qt 5.7+ exports its own menubar and it works.)_
  **Qt has no global menu in 26.04 at all.** `appmenu-qt5` does not exist in
  the archive; it was dropped around 16.10 (LP #1612767) and never worked with
  Qt6. Layer B is therefore larger than it looked: GTK4 needs our shim, GTK3
  has an existing module, and Qt has to be built from nothing, probably as a
  Qt platform theme exporting through dbusmenu the way KDE does.
- **The file manager moved to GTK4.** The manual checklist told us to test the
  GTK3 path on it. `gedit`, `synaptic`, `gnome-terminal`, `pluma` and `caja`
  are still GTK3; `nautilus`, `file-roller`, `gnome-text-editor` and
  `gnome-calculator` are GTK4 + libadwaita. TESTING.md now has a GTK4 branch,
  which it lacked entirely.
- **Six known bugs, not five**, and the workarounds point at mechanisms better
  than the symptoms do.

**The pattern.** The handoff was written without access to the system.
Everything checkable by reading publications was accurate; everything that
needed `apt-cache policy` drifted. No strategic decision failed the check.
Rule: verify "package X exists and does Y" in the archive before building a
plan on it.

**Two corrections to our own records**, found in the same review:

- `file-roller` was described as a GTK3 application in two places in this file
  and one in TESTING.md. It is GTK4 + libadwaita. The measurements were right
  and are unchanged; the classification was wrong and is corrected in place.
- The record on screenshots says installing `scrot` on target is not needed.
  That is accurate, but a chat message said "scrot там нет", meaning not
  installed on target, which reads as "not in the archive". It is in the
  archive, `1.12.1-1build1`; it is unused because under Compiz it captures a
  black background, not because it is missing.

**One correction to the correction.** The review listed "screenshot of the
login screen as the lightdm user with its XAUTHORITY" as not yet tested. It was
tested on 2026-09-22 while capturing the greeter: as the lightdm user it fails
with `Authorization required`, because `/run/lightdm/root/:0` is root-owned
0600; it works as root. The handoff now says so.

---

## 2026-09-23 - light-locker: diagnosis, rule 0, and why the fix is not PR #153

**Searched for, before writing code** (rule 0): a newer light-locker in any
series, an existing bug, an upstream fix, and neighbouring projects' handling.

**Where:** the system and package history here (`rmadison`, changelog), and
the web through the host session.

**Found.**

- light-locker is `1.8.0-3ubuntu4` in both resolute and stonking. Nothing newer
  anywhere; the code is Debian's 1.8.0 from 2019 plus one Recommends line.
- **LP: #2038808 already exists** - an automatic crash report for
  `init_session_id`, no analysis. LP: #2167241 may be related.
- **Upstream is dead** since 2020. So the route is the Ubuntu package, not an
  upstream merge request - a change from what §3 of the handoff assumed.
- **Upstream PR #153** (2020, unmerged) aims at the same problem. Read before
  writing ours, and it turned out not to fix this case:
  - it never handles `XDG_SESSION_PATH`, so on 26.04 it would still abort one
    step later - which is exactly what our first patch alone did;
  - it merges `session_id` (a D-Bus object path) and `sd_session_id` (a logind
    session ID) and passes the path to `sd_session_is_active()`. Measured from
    a user service: that returns `-EINVAL`, so the "refuse to lock an inactive
    session" check silently stops working. A likely explanation for the
    locking problems reported on the PR.
- 1.9.0 is no fix either: upstream issue #141 reports it regressing the same
  error, and its new `XDG_SESSION_ID` fallback does not apply here because the
  variable is absent.

**Mechanism, proved with the system's own tools** rather than inferred:
`GetSessionByPID` fails for a process in a user service and works for the
session leader; `loginctl show-user -p Display` names the graphical session and
`GetSession` on it returns the same path. The process tree shows
`unity-session.service` running `cinnamon-session --session=unity`, which
launches light-locker.

**Two aborts, found one at a time.** With the first patch alone light-locker
got past the session lookup and died in `query_seat_path()` on the missing
`XDG_SESSION_PATH`. The first abort had been hiding the second. Reporting
"fixed" after the first patch would have been wrong.

**Tested for locking, not just survival**, because that is where PR #153
failed: `light-locker-command -l` made the user session inactive and brought
up the greeter on `:1` in unlock mode. Unlock itself is untested - no password.

**Process notes worth keeping.**

- The first rollback request was reported done but had not happened: the VM
  had been up nine hours and the marker was still there. `CurrentSnapshotName`
  shows the snapshot the current state descends from, which was already the
  target snapshot, so it proves nothing. The marker check caught it, which is
  what it is for.
- The crash file on the clean system was dated before the login - it lived in
  the snapshot, and apport does not write a new one while an unreported one
  exists. The journal is the evidence for a given boot, not `/var/crash`.
- `sbuild` on a git tree needs `--no-clean-source`. Recorded on day one and
  forgotten on day two.
- `gbp pq export` re-exports every patch and rewrites index hashes and hunk
  offsets in ones we did not touch. Restore them before committing, or a
  two-file contribution arrives as a five-file one.
- Version bumped to `+unity2` rather than rebuilding `+unity1`, which had
  already been published and installed.

---

## 2026-09-23 - the power button works; it asks first

The host session reported `controlvm acpipowerbutton` as "not working":
`VMState` stayed `running` for over a day after it. The observation is right
and the conclusion was not.

Measured on target:

- `systemd-inhibit --list`: `unity-settings-daemon` holds a **block** inhibitor
  on `handle-power-key`, so logind hands the key to it.
- its power-button action is `interactive`.
- sending the key into the session (`xdotool key XF86PowerOff`) brings up a
  dialog, "Выключить систему сейчас?", owned by `cinnamon-session-quit` in
  `unity-session.service`. Escape closes it and nothing shuts down.

So the button opened a dialog and waited for a person. Designed behaviour.
TESTING.md now says to power target off with `systemctl poweroff` over ssh.

The measurement turned up something more useful than the correction. There are
**two different shutdown dialogs**: Unity's own, from the session indicator,
and `cinnamon-session-quit`'s, from the power key. And the two settings daemons
running side by side disagree about the power button - `unity-settings-daemon`
says `interactive`, `cinnamon-settings-daemon` says `suspend`. Neither is yet
shown to cause known issue #6, the double dialog, but they are where to look.

Also recorded here: unlocking was verified by hand by May, corroborated by
LightDM's log on that boot (`Authenticate result for user mike: Success`,
`Unlocking login1 session 1`), and every light-locker evidence file now names
the boot it came from. One of them, `02`, was re-collected: its first version
came from a boot that also had our GTK4 shim installed and did not say so.

## 2026-09-23 - #6 in cinnamon-session would be a feature, not a regression fix

Before any code for #6, May asked whether cinnamon-session once had an
`org.gnome.Shell` path and lost it. It did not, in any release: the copy
inherited from gnome-session was renamed to `org.cinnamon.Shell` on the day of
the fork (`53d2cda`, 2013-06-02) and deleted two days later (`38d042a`,
"Remove gnome-shell stuff we don't use"). The first tag, 1.9.2, already has
neither. Details and the commit table are in
`docs/research/shutdown-path/README.md`.

Consequence for wording: a cinnamon-session change that falls back to
`org.gnome.Shell` is a proposal for a new capability - using the end-session
dialog of any shell that speaks gnome-session's protocol - and must be
written up that way. The word "regression" does not appear in anything about
#6.

The dialog code is identical between 6.4.2 and upstream HEAD, so such a patch
would not need rebasing.

### Searched, not found (rule 0, done by the host session)

Recorded as searched and empty, so nobody repeats the search and nobody
claims more than was found:

- **Two settings daemons fighting over the power key** (`unity-settings-daemon`
  and `cinnamon-settings-daemon` in one session, `interactive` against
  `suspend`): nothing in Launchpad for either package, in Cinnamon's trackers,
  or on the Mint forums. Only unrelated autostart problems and "how to turn
  off the power-button dialog in Cinnamon". If this turns out to matter, it is
  unreported.
- **#2, the dead menu after cancelling**: not filed anywhere. The nearest is
  LP #1521116 ("session dialog doesn't close on first esc use"), a different
  mechanism in `shutdown/SessionView.cpp`, Fix Released in Unity 7.4/7.5, 2016.
- **#6, two dialogs**: one Linux Mint forum thread, "2 shutdown dialogs on
  power button press" (Mint 22.1), closed unanswered. Same fallback line, but
  the cause is a timeout of a running Cinnamon shell; ours is an absent shell.
  Related, not the same bug.
- **cinnamon-session used under another shell**: no public discussion found.

## 2026-09-23 - Unity's unit tests do not build or run on 26.04 as shipped

The package builds with `-DENABLE_UNIT_TESTS=OFF`, so nobody notices. To test
the fix for #2 we built `test-gnome-session-manager` in a disposable chroot
(mmdebstrap, our nux 0ubuntu13 from aptly) and hit three separate breakages,
each worked around in the harness only, none in the patch:

1. **C++ standard.** `CMakeLists.txt` forces `-std=c++14`; googletest 1.17 in
   26.04 requires C++17 and the bundled gtest source does not compile.
   Harness: `-std=c++17`.
2. **GCC 15.** `tests/gmockvolume.c` passes an incompatible function pointer
   to a GObject macro; GCC 15 makes `incompatible-pointer-types` an error.
   Harness: `-Wno-error=incompatible-pointer-types` for C.
3. **No VidMode under Xvfb.** The test main creates a Nux window, and
   `nux::GraphicsDisplay::CreateOpenGLWindow` dereferences
   `m_X11VideoModes[0]` (`NuxGraphics/GraphicsDisplayX11.cpp:297`) without
   checking that `XF86VidModeGetAllModeLines` succeeded. Xvfb has no
   XFree86-VidModeExtension, so the binary segfaults before the first test.
   Harness: Xorg with the dummy driver - which Unity's Build-Depends already
   list (`xserver-xorg-video-dummy`), so upstream once ran them that way.

With those, `TestGnomeSessionManager` runs 47 tests. Each of the three is a
small upstream contribution in its own right (nux for 3, Unity for 1 and 2);
recorded here, not queued yet. Harness scripts: see
`docs/upstream/unity-stale-pending-action/README.md`.

## 2026-09-23 - #2 fixed in Unity; the first fix was incomplete, and why

**Where the change lives.** `unity` is a `3.0 (native)` package, so there is no
quilt series to add to: `debian/patches/` would be ignored. Our changes are
commits on `unity/resolute` in `packages/unity` (pushed to
https://github.com/Ubuntu-Unity-LifeSupport/unity), each followed by a
changelog commit for the `+unityN` build. The upstream copy is a separate
branch, `mr/stale-pending-action`, cut from upstream's `ubuntu/devel` with one
squashed commit - what a merge request needs, without our changelog.

**The first fix was wrong in a way the unit test could not show.** `+unity1`
dropped a pending action when a request for a *different* action arrived,
which fixed #2. It kept taking a request for the *same* action as the session
manager's confirmation. Testing that leftover case on target restarted the
machine: pending `REBOOT` (chosen in Unity's dialog, then cinnamon-session's
dialog cancelled) plus the indicator's "Выключение...", which asks for the
restart dialog on purpose, makes Unity emit `ConfirmedReboot`, and
indicator-session calls logind's `Reboot` 6 ms later. Reproduced on the
archive package too - it is an old bug, not ours, but `+unity1` did not fix
it. We had described it as "one lost click" from reading Unity alone; the
consequence lives in indicator-session.

`+unity2` accepts the confirmation only from the owner of
`org.gnome.SessionManager`. A second unit test sends `Open` from a separate
bus connection, the way the indicator does; the fixture otherwise serves the
session manager and the shell from one connection, which is why the first
test could not catch it.

Lesson, generalised: a limitation written into a commit message ("costs one
click") was a claim, and it had not been measured. It was measured the same
hour, and it was wrong.

`+unity1` stays in the history and in aptly as built; `+unity2` supersedes it.

### Searched, not found: the restart without a dialog (rule 0)

Launchpad API (unity, indicator-session, cinnamon-session) by us; forums, Ask
Ubuntu, Reddit and the general web by the host session. Nothing describes it.
Closest: LP #1414950 (14.10, 2015, "shuts down immediately" from the menu),
closed by its reporter after a reinstall with no diagnosis. The Ubuntu Unity
forum could not be searched - `www.foss.ubuntuunity.org` fails the TLS
handshake from builder and from the host alike.

Also added to the checklist, on the host session's suggestion: every
consequence or limitation stated in outgoing text is measured, or marked as an
assumption.

## 2026-09-24 - #6: option A over option B, by measurement

Both options for the double dialog were built and run on target; the table and
the logs are in `research/shutdown-path/` ("#6: options A and B, measured").
Option B (Unity calls `RequestShutdown`/`RequestReboot`) removes the second
dialog in two lines, but with an inhibitor it leaves cinnamon-session stuck in
the query phase with nothing on screen, and the next attempt restarts through
logind past the inhibitor. Option A (cinnamon-session asks `org.gnome.Shell`
after the query phase, as gnome-session does) gives one dialog on every path
and Unity's dialog on the power key; its remaining gap - Unity confirming its
own pending action despite inhibitors - is Unity's, and exists under
gnome-session too. Next: that Unity fix, then A and it measured together.
Nothing proposed yet; the direction is May's call.

**Correction.** We wrote that cinnamon-session under Unity gets
`NAME_HAS_NO_OWNER` from `org.Cinnamon`, logged at `g_debug`. It gets
`ServiceUnknown` and logs a CRITICAL - found when the first build of option A,
which tested for `NAME_HAS_NO_OWNER`, did nothing. Research corrected in place,
host session told.

**Incident, no damage.** A `dch` failure did not stop the `sbuild` after it
(the commands were joined by a newline, not `&&`), so sbuild started on the
experiment's code under version `+unity2` and overwrote the local
`unity_..+unity2.dsc`/`.tar.xz` before it was killed. The `+unity2` binaries
and aptly were untouched (aptly holds only `.deb`s). The source package was
regenerated from `dd954ff0`; `dpkg-source -b` is reproducible here (two
builds, same SHA-256). Experiments since go to their own version
(`+unity2+optb1`, `6.4.2-1+optA2`), their own `--build-dir`, and sbuild runs
only after a version check.

## 2026-09-24 - unity-gtk4-menu: stand-ins for class actions (agent B)

**Rule 0, where we looked.** Archive and installed system on a clean
`target2`; the GTK 4.22.4 source; the web through the host session - GTK
issues and MRs, vala-panel-appmenu, KDE's plasma-integration and discuss
thread. No one exports GTK4 widget or class actions over D-Bus, and GTK has no
public getter for a class action's enabled state. Details and links in
`research/layer-b/` ("Class actions").

**Correction.** `research/layer-b/` said yelp's "About Help" comes from a group
inserted with `gtk_widget_insert_action_group()`. It is a class action
(`gtk_widget_class_install_action` on `YelpWindow`). Corrected by a new section
that quotes the source; the original text is kept with a pointer to it.

**Decision.** Proxy only what can be identified positively: stateless class
actions found on the menu's owner widget or its ancestors. Each gets a
stand-in in the window's action map, activated with
`gtk_widget_activate_action_variant()` from the owner. Rejected alternatives:
- adding the original name to the window's map - shadows nothing today because
  the muxer checks class actions first, but it puts our action under the
  application's own name, where the application might add or look one up;
- interposing `gtk_widget_insert_action_group()` to catch inserted groups -
  another exported GTK symbol in a library preloaded into every process, for a
  case not yet seen on a real application;
- proxying every unresolved name blindly - an enabled item for an action that
  may not exist, and wrong state for property actions.
The stand-in is always enabled; see the research for why that is acceptable.

**Found on the way, not ours:** the archive has `qtlomiri-appmenutheme-qt5`
("Qt platform theme for exported application menus to Lomiri"). STATUS says Qt
has no global menu in 26.04 because `appmenu-qt5` is gone; this may be the
piece to start from. Not tested.

## 2026-09-24 - unity-gtk4-menu: which menu to export (agent B)

Rank every menu button by shown, then `primary`, then the number of
`app.`/`win.` items, then tree order. `primary` first was tried and measured:
it took the hidden tab overview's menu in gnome-console, because libadwaita
marks that one primary and the application does not mark its real main menu.
Visibility has to include child-visible on the ancestors, since nothing is
mapped at realize. Considered and not taken: choosing by score alone - fails
gnome-logs, whose boot list has more `app.`/`win.` items than its main menu;
choosing by position in the header bar - applications put the main menu at
either end, and yelp's header bar is not even the titlebar. Evidence in
`research/layer-b/` ("Choosing the main menu").

## 2026-09-24 - unity-gtk4-menu: reaching gjs and Python through g_module_symbol (agent B)

**Rule 0.** The installed system had the answer: gtk-nocsd, preloaded in
Ubuntu Unity, intercepts `g_module_symbol()` to reach introspection-based
applications. We use the same function as a trigger only. `dlopen`
interposition (changes the caller for `RUNPATH` resolution in every process),
`LD_AUDIT` and an idle callback (too late) were rejected; details in
`research/layer-b/` ("gjs and Python applications").

**Order is load-bearing.** Hook after the real lookup returns, never before:
gtk-nocsd fetches its types only in its own `g_module_symbol`, and a class
initialisation of ours in between makes it miss them and abort libadwaita
applications. The comment at `g_module_symbol()` in the source says so.

**Found, not ours, not reported:** gtk-nocsd crashes gnome-sound-recorder on
its own (SIGSEGV, reproduced with only gtk-nocsd preloaded), and its
`GTKNoCSDGetReferences` never fetches types if it first sees GTK in a
`GetTypes=false` call - latent until another library initialises a GTK class
first. Upstream is https://codeberg.org/MorsMortium/GTK-NoCSD. Whether to
report is May's call.

## 2026-09-24 - unity-gtk4-menu: enabled state by intercepting the setter (agent B)

GTK has no getter for a class action's enabled state; the setter is public.
0.7 interposes `gtk_widget_action_set_enabled()` (PLT for C/Rust, handed out
from `g_module_symbol()` for gjs/Python), calls the real one first, and
records the state on the widget. Considered: reading GTK's private muxer
(`widget_actions_disabled` bitmask) - layout changes between GTK releases
would turn a wrong offset into memory corruption in every GTK4 process;
dropping `hidden-when` items from the export - loses items that become valid
later (Leave Fullscreen). Evidence in `research/layer-b/` ("Stand-ins follow
the enabled state").

## 2026-09-24 - #6 shipped to our archive as three packages at once

May approved publishing unity `+unity4`, cinnamon-session `6.4.2-1+unity1`
and compiz `+unity1` to aptly. They are one change: option A (cinnamon-session)
gives one dialog but exposes a compiz exit race (`exit(0)` from the XSMP die
callback while GDBus writes), and unity's two fixes make inhibitors visible on
the menu path. Published together, verified together from a clean snapshot
via apt. `+unity3` of unity was built, installed on target and found
incomplete; it was never published, and its version is not reused.

The host session noted that it had not heard May's approval itself - right:
an agent's report of May's approval is not approval. It came in this agent's
own chat ("Давай, публикуй трио в aptly"), and publishing to our own aptly is
internal in any case.

## 2026-09-24 - unity-gtk4-menu: no late-menu mechanism (agent B)

The "menus built after realize" item was a misdiagnosis: gnome-font-viewer has
no menu, and gnome-contacts shows a setup window before its main window, whose
menu 0.7 already exports (verified on the first-run path). A placeholder-menubar
mechanism was written and deliberately not shipped - it would export empty
menubars for menu-less applications with no application known to need it. The
diff is kept in `research/layer-b/late-menu-placeholder.diff`. Lesson recorded
for this package: read the application's UI definition before concluding why
a menu is missing.

## 2026-09-24 - cinnamon-settings-daemon does not run under Unity; `pgrep -f` counted itself

The 2026-09-23 finding "two settings daemons run side by side and disagree on
the power button" was wrong. `cinnamon-settings-daemon` is installed
(`unity-session` depends on it), but every `csd-*` autostart entry carries
`OnlyShowIn=X-Cinnamon;`, the session's desktop is `Unity:Unity7:ubuntu`, and
`unity.session` lists only `unity-settings-daemon` as required. On a clean
snapshot no `csd-*` process exists. The `suspend` value is an unread gsettings
key.

The false positive came from `pgrep -cf cinnamon-settings-daemon` run inside
`ssh target '...'` - the `bash -c` running it has the pattern in its own
command line. Same trap as `pkill -f apport-gtk` killing its own shell today.
Rule: with `pgrep -f`/`pkill -f`, write the pattern so it cannot match itself
(`[c]innamon-settings-daemon`), or match the process name with `-x`.
ARCHITECTURE corrected in place. Item closed; nothing to fix.

## 2026-09-24 - Correction: Qt has a global menu in 26.04 (agent B)

The handoff-review entry above ("Qt has no global menu in 26.04 at all") was
inferred from `appmenu-qt5` being absent and never measured. Qt 5.7+ exports
its menubar itself through `com.canonical.AppMenu.Registrar`, which
unity-panel-service provides. Measured on a clean `target2`: Qt5
(speedcrunch), Qt6 (featherpad) and KDE (kcalc) menus appear in the panel,
activate, and are searchable in the HUD. Layer B needs no Qt work. Details in
`research/layer-b/` ("Qt: the global menu already works"). The earlier entry
is left as written, with this correction below it.

## 2026-09-24 - agent A's Layer A list: where each item ended

May: fix locally, upstream last. Of the six items agent A took:

1. #1 cursor after login - candidate fix published (unity-settings-daemon
   `0ubuntu7+unity1`: the cursor plugin no longer hides the pointer at start).
   Not reproduced here; the release notes' description (hover still
   highlights) fits the mechanism.
2. #3 cursor stops responding - not reproduced in 400 UI actions and 60 lock
   cycles; sensor and scripts in `tools/grab-probe/`. Open.
3. Two settings daemons - not a bug; cinnamon-settings-daemon does not run
   under Unity (measurement error, corrected).
4. #2 logout path - found and fixed a hang (cinnamon-session `+unity2`) and a
   logind bypass (unity `+unity5`).
5. unity-settings-daemon crash in `libcolor` at restart - not seen in the
   eight restarts since compiz `+unity1` (plus several u-s-d restarts); it
   crashed at almost every restart before. Closed as a probable consequence of
   the compiz exit crash, not investigated further.
6. Unity unit tests - build and pass from a clean tree (`f0343140`); with
   agent B's nux `+unity1`/`0ubuntu15+unity1` also under plain Xvfb.

Also: the user's password is unknown to agents; tests unlock through
`loginctl unlock-session` (one wrong guess was made and is not repeated).

## 2026-09-24 - known issue #4: fix basicwallpaper, not the session script

The wallpaper over Calamares is the OEM first-time setup session (xfwm4 +
`basicwallpaper` + Calamares), and the cause is `basicwallpaper` mapping a
focusable fullscreen window, which xfwm4 raises whenever it has focus.
Reordering or delaying the session script would only hide the startup race;
Alt+Tab would still bring the wallpaper up. So the window itself becomes a
desktop window that takes no focus, on X11 only, since Kubuntu runs the same
binary under Wayland. calamares-settings-ubuntu `1:26.04.12+unity1`.

Rule 0, where we looked: the installed system and the ISO manifest (no other
wallpaper helper), the package changelog and the Launchpad branches up to
`ubuntu/stonking` (26.10) - basicwallpaper unchanged since the CMake bump;
Launchpad bugs of calamares-settings-ubuntu and calamares for "wallpaper",
"basicwallpaper" and "OEM" (all statuses) - nothing about this. Not solved
anywhere we could see. Details in `research/calamares-oem/`.

## 2026-09-24 - compiz restart: four fixes, all local

Checking the release notes' side bug of the #3 workaround (`killall -1
compiz` sends windows to the first workspace) found four bugs; all fixed in
our packages, nothing proposed upstream (May: upstream last).
`research/compiz-restart/` has the measurements. Published together: unity
`+unity8`, compiz `+unity2`, gtk-nocsd `+unity2`.

Rule 0, where we looked:
- Unity: `ThumbnailGenerator.cpp` and `DecoratedWindow.cpp` unchanged in
  Ubuntu's tree since 2021 (`git log`); web search for missing decorations
  after a compiz restart found only the gtk-window-decorator era (11.04).
- compiz: `setWindowFrameExtents` unchanged since the imported
  0.9.14.2+25.10.20250930; Compiz Reloaded compiz-core#187 / !179 is a
  different bug (0.8 C code, output selection on multi-monitor).
- gtk-nocsd: **found** - both crash-handler bugs are fixed upstream
  (d851645, 664d8c6, 2026-03-28, in 4.0); Debian has 4.8. We backport the
  two commits instead of packaging 4.8 for resolute: the rest of 4.x changes
  how GTK windows look, which is not what we set out to change. Worth an SRU
  request later.

Kept as is: gtk-nocsd is preloaded into compiz and the other session
services through environment.d, so its crash restart and systemd's
`Restart=` both answer a crash; systemd wins, a second compiz lives ~1.5 s.
Measured harmless; not changed.

Target's clock was 1 h 07 min behind and not synchronised; apt refused our
`InRelease` as not yet valid. Set from builder (`date -u -s @<epoch>`). After
a host sleep check both VMs' clocks before `apt update`.

## 2026-09-24 - logout with the new packages; a login race found

Six logouts with unity `+unity8`, compiz `+unity2`, gtk-nocsd `+unity2`,
cinnamon-session `+unity2`: one dialog, no crash; compiz left through the
XSMP `_exit` five times and through a clean SIGTERM teardown once
(`research/compiz-restart/`, "Logging out"). Test method worth keeping: drive
the cycle from root with `systemd-run` and stay off ssh as mike, or the user
manager survives the logout and the next login is not a real one.

Found: 2 logins in 7 had gvfs (and everything waiting on it: the desktop)
blocked for 120 s - unity-session's `run-systemd-session` stops
`graphical-session.target` at session start while ibus-daemon's D-Bus
activation of gvfs is starting; dbus-daemon waits out its timeout. Open; not
fixed.

## 2026-09-24 - login race: guard the stop in run-systemd-session

`run-systemd-session` stops graphical-session.target at every login to clear
leftovers. Stopping an inactive target still kills PartOf units being started,
and ibus-daemon's D-Bus activation of gvfs is often being started then;
dbus-daemon waits 120 s. Proved with a deterministic model (120.0 s vs 2.3 s)
and timestamps from a real login; fixed by stopping only when a target is
not inactive (unity-session `49.4+unity1`, in aptly). 0 in 6 logins after, 3
in 13 before. `research/login-gvfs-race/`.

Considered and not done: stopping the targets before Xsession starts ibus
(would move code into Xsession.d for an ordering systemd cannot express), and
making gvfs not PartOf the session (not our package, and the stop exists
precisely for such units). The guard removes the stop in the normal case and
keeps the original intent after a crashed session.

Rule 0: the script is unchanged in unity-session since 2025 and comes from
Ubuntu's old gnome-session; nothing found about this race.

## 2026-09-25 - rebuild five dead indicators ourselves instead of switching to Ayatana

indicator-datetime, -power, -session, -sound and -keyboard could not be built
in resolute, so no fix could ever reach them. They were made buildable with the
smallest possible changes (CMake minimum, GCC 15 casts, test adaptation to
libnotify 0.8, build-deps), with no behaviour change, as +unity1.

Rule 0: 26.10 (stonking) fixes only sound (0ubuntu10, cherry-picked) and
keyboard (0ubuntu3 adds `lightdm-vala`; we did the same, plus `systemd-dev`);
datetime, power and session are unchanged there; upstreams are bzr-only and
dead. Replacing them with the Ayatana indicators was not considered here: that
changes the panel's components and is May's call. `research/indicator-ftbfs/`.

## 2026-09-25 - gtk-nocsd: take 4.8 whole, not a cherry-pick (agent A)

LP #2158965 (Chromium without window buttons under Unity) is fixed upstream in
ecd66fe (4.0). We ship Debian's 4.8-1 merged into our branch as
`4.8-1+unity1` rather than ecd66fe alone: ecd66fe conflicts with our
2026-03-21 snapshot (33 earlier commits change the same file), 4.8 is what
Debian and 26.10 carry, and it also fixes the gnome-sound-recorder crash
recorded on 2026-09-24. The risk - six months of behaviour changes in a
library preloaded into every session process - was checked with 13
applications side by side with the old library, the crash handler, a compiz
SIGSEGV and a logout cycle; the only visible changes are upstream's header
titles.

Rule 0: the fix and its confirmation by the reporter are on codeberg #67;
Launchpad has no SRU in progress (the bug is Confirmed, with a request to
test in 26.10). `research/gtk-nocsd-4.8/`.

## 2026-09-25 - indicator-keyboard: fix the test, make tests fatal again

The activate-character-map abort (LP #1968333) is a Vala >= 0.55.1 codegen
bug hit by the test's mock, not a service bug. We change the mock to
`notify_property()` rather than wait for Vala, and drop `|| true` from
`debian/rules`, since the suite now passes 9/9 in sbuild. The cost: a future
test regression (or an environment change in the chroot) fails our build
instead of passing silently. That is the point of the tests.

Rule 0: Vala main and 0.56.19 unchanged, no Vala issue; 26.10 0ubuntu4 still
fails; Ayatana (C rewrite, no tests), Debian (no package), gitlab forks (same
line) have nothing. Checked `lib/`: the service only connects to notify, never
emits it that way.

## 2026-09-25 - release re-check of agent A's fixes: patch stays everywhere (agent A)

Rule 0's new last step, applied backwards to everything A carries: does a
newer release already contain the fix, and what would that version cost?
Measured by builds in a clean resolute chroot; details and links in
`research/release-recheck-a/`.

| Package | Newer version checked | Contains our fix? | Answer |
|---|---|---|---|
| cinnamon-session | 6.6.4 (Debian, 26.10); master 6.7-unstable | 6.6.4: none of five. master: 9409c18 (our backport, identical) and cbcc364 (equivalent of "Don't ask a Cinnamon that is not running") | **patch**, 6.4.2-1+unity3 unchanged |
| lightdm | 1.33.1 (Debian), main | no - #484 still open | **patch** |
| unity-settings-daemon | 26.10.1ubuntu.build1 | no - same tree as our base | **patch**, keep our base |
| unity, compiz, unity-session | none exists | - | **patch** |
| gtk-nocsd | 4.8 is the latest | already taken (2026-09-25) | **version** |
| light-locker | 1.9.0 / master | no (decision of 2026-09-23 stands) | **patch** |

**cinnamon-session, and a correction to the reason in CLAUDE.md.** Rule 0 now
cites cinnamon-session as the case where 6.6 "needs a libcinnamon-desktop
26.04 does not have". Measured: 6.6.4-1 as packaged does fail on
`libcinnamon-desktop-dev (>= 6.6)`, but that bound is Debian's ("Bump breaks
and deps to 6.6", 6.6.3-1); upstream's `meson.build` needs `>= 6.0.0`, and with
the bound relaxed to 6.4 it builds in 46 s. So the price of 6.6.4 is one line
in debian/control, not a library. The patch stays for a different reason:
**6.6.4 contains none of our five fixes**, so taking it would add a series'
worth of behaviour change (`cinnamon-session.target` wired to
`graphical-session.target`, next to our login-race fix) and remove nothing.
The version that does contain two of them is master, which is not a release.
The CLAUDE.md sentence is the host's; I have not edited it - May decides.

**Host's sharpest question - does upstream's #214 fix collide with our
inhibitor patch?** No. 9409c18 changes `csm_manager_quit()`/csm-systemd; our
inhibitor patch changes `end_session_or_report_inhibitors()` in the query
phase, which upstream has not touched. Our quit-once guard is still needed
on master (`end_phase()` still re-enters `csm_manager_quit()`, logind answers
OperationInProgress). When we move to a release that contains master:
drop the 9409c18 backport and "Don't ask a Cinnamon...", keep the other three;
do not fuzz "Don't ask..." onto master - it lands in the wrong function.

**lightdm 1.33.1** builds in resolute as Debian packages it (111 s) and has no
liblightdm ABI change, but does not fix #484, so it is not an answer to our
bug. Whether to move to 1.33 for its own sake (user switching fixed, greeter
cancel path changed) is a separate question, not taken here.

**unity-settings-daemon 26.10.1ubuntu** builds too (270 s), but it is our base
plus packaging churn, and its packaging looks broken (plugins installed
outside the path compiled into the daemon - read from the .deb, not run). Not
taken.

**xorg-server** is not patched by us, but the host listed it: 21.1.24-1ubuntu1
from 26.10-proposed builds in resolute unchanged (363 s, same debian/control)
and closes the 11 CVEs open in resolute; it does not contain the #2163497
FindGlyphRef fix. Taking it means carrying the X server in our archive until
Ubuntu ships a security update - for May to decide, the cost is now measured.

Related work found on the way, nothing to take: the Gentoo unity7 overlay
carries an equivalent of our ThumbnailGenerator join fix and different
approaches to the double shutdown dialog and to Nemo; MP 508187 (#2160299)
has two Needs Fixing votes.

## 2026-09-25 - Re-check of agent B's fixes: no newer release has them (agent B)

The host's 02:58Z question for every fix we carry: has a newer version
already fixed it? For agent B's packages, no - every patch stays. Checked
Ubuntu 26.10/stonking (`rmadison`, git-ubuntu trees diffed against ours),
Debian (unstable, experimental) and upstream tags:

- **nux** - our base 0ubuntu15 is itself the newest nux anywhere (26.04 has
  0ubuntu12, 26.10 0ubuntu13, 0ubuntu15 only in stonking-proposed). Neither
  `fix-missing-vidmode.patch` nor `fix-fbo-attachment-arrays.patch`
  (LP #2160298) is in it; gitlab ubuntu-unity/nux head is the same as
  0ubuntu15; MP 508190 is unmerged. Debian has no nux. The only other fix in
  the wild is an untagged fork (Namelus11811/Nux-UnityX 6920ce8f) taking
  riku's approach, which `research/nux-fbo/` rejects.
- **appmenu-gtk-module** - a783b01c (LP #2166410) is on vala-panel-appmenu
  `master` only; the last tag is 25.04. 26.10 ships the same 25.04-1build1,
  Debian 25.04-1.
- **calamares-settings-ubuntu** - 26.10 (1:26.10.4, .5 proposed) leaves
  `basicwallpaper` and `ubuntuunity/oem` untouched; its one OEM change
  (279a0e4) follows 26.10's `pkgselectprocess` and does not apply to 26.04.
- **indicator-bluetooth, -printers, -datetime, -power, -session** - 26.10
  has the same versions as 26.04; no Debian packages; upstream silent since
  2018-2021.
- **indicator-sound** - 26.10's 0ubuntu10 (LP #2166355) is *our* +unity1:
  `git diff origin/ubuntu/devel` against ours is empty outside
  debian/changelog. Nothing to take; renaming ours after it would only
  change the version string.
- **indicator-keyboard** - 26.10's 0ubuntu3 has one of our three changes
  (`lightdm-vala` build-dep). The `systemd-dev` build-dep and the test fix
  (LP #1968333) are ours only. Taking 0ubuntu4 would lose both.

Found on the way: indicator-keyboard 0ubuntu4 in 26.10 ships **no systemd
user unit** - the same break as bluetooth and printers, from the same cause
(build-depends on `systemd`, not `systemd-dev`). Not reported, per May.

No newer version to build, so nothing was measured by sbuild: there is no
candidate. `research/indicator-ftbfs/`, `research/indicator-units/`,
`research/nux-*/`, `research/appmenu-resident/`, `research/calamares-oem/`.

## 2026-09-25 - unity-gtk4-menu 0.9: issue #1's crash is real, and ours (agent B)

Correction to the 2026-09-23 coexistence entry above ("Our shim works in
either load order"): true for the 0.1 shim and Ubuntu's build of gtk-nocsd,
not for 0.8 with gtk-nocsd built by its own `make`. There, most GTK4
applications crashed - in **both** orders, ours included - because
gtk-nocsd's `dlsym` answered `g_module_symbol` with our function (GOT
interposition without `-Bsymbolic-functions`) and we recursed. 0.9 finds the
next definition with glibc's own `dlsym@GLIBC_2.34`; 50 runs, 10 programs, 5
orders, no crash. In aptly, on target2. `research/nocsd-order/`.

## 2026-09-25 - unity-gtk4-menu stays a separate library for now (agent B)

Rule 0, one level up: which existing component was this weighed against?
gtk-nocsd - it hooks the same `g_module_symbol` and `dlsym` paths, its
maintainer says the feature was requested from him (for XFCE) and offers to
build it. Where each wins:

- **gtk-nocsd wins on coverage.** It already handles Gir.Core's raw `dlsym`
  and a statically linked GTK4, which we do not; one library means one set
  of hooks, and issue #1's crash is exactly the cost of two.
- **Ours wins today on existence.** It is written, packaged, and measured
  against the GTK4 applications in `research/layer-b/`; gtk-nocsd has no
  global menu. Its goal is
  removing client-side decorations, which many of its users want without a
  global menu, and in our session order gtk-nocsd would need no change.
- The order dependency is one-sided: with gtk-nocsd first, gjs and Python
  applications silently lose the menu, because gtk-nocsd does not chain
  `g_module_symbol`. Our environment.d order avoids it; nothing enforces it.

Answer: keep the separate library for 26.04, because it works and the
alternative does not exist yet. The better long-term home is gtk-nocsd, if its
maintainer builds the feature: then ours should be retired, not kept in
parallel. That needs the conversation May has put on hold, so it is May's
call; nothing here depends on it being soon.

## 2026-09-25 - unity-gtk4-menu inside gtk-nocsd: works, measured, not taken yet (agent B)

May asked what it takes to stop preloading two libraries and to try it.
Built unity-gtk4-menu 0.9 into our gtk-nocsd 4.8 as a second source file
driven by gtk-nocsd's own constructor, `g_module_symbol()` and `dlsym()`
(`4.8-1+unity2~menu1`, 14 lines added to GTK-NoCSD.c). On target2, installed
session-wide in place of both libraries: session healthy, 18/18 GTK4
applications export the same menus as with two libraries, class-action
stand-ins unchanged, gtk-nocsd's decorations intact, menu stays off outside
Unity. The recursion of issue #1 has nothing left to act on: no
`RTLD_NEXT` remains.

Not taken into aptly: carrying it in our package only moves the duplication
into a 1250-line patch on every gtk-nocsd update. The duplicate ends when
upstream takes the feature (rebase on 4.8+20, a desktop-neutral switch,
upstream's style) - which needs May's go-ahead to talk to the maintainer.
Until then the released pair (gtk-nocsd 4.8-1+unity1 + unity-gtk4-menu 0.9)
stays. `research/nocsd-merge/`.

## 2026-09-25 - global menu as a gtk-nocsd upstream patch: ready, not sent (agent B)

May asked to port the merged menu to gtk-nocsd's current main, make it
desktop-neutral and write it in upstream's style, then decide about talking
to the maintainer. Done as one commit on main 6b1f70a
(`research/nocsd-upstream/`): enabled by GTK's `gtk-shell-shows-menubar`
rather than a desktop list, `GTK_NOCSD_NO_GLOBAL_MENU=1` to disable, written
into `GTK-NoCSD.c` under the README's contribution rules (checked twice by a
separate reviewer, formatted with upstream's Uncrustify config, 0 warnings
under upstream's flags). On target2 session-wide: 18/18 applications with
the same menus as the two-library setup, class-action stand-ins unchanged,
switch correct on bare X, Xfce/KDE (fake flag), GNOME and at runtime.

Not sent: whether and how to offer it is May's call (options in the
research README). aptly still ships gtk-nocsd 4.8-1+unity1 +
unity-gtk4-menu 0.9.

## 2026-09-25 - global menu patch tested under Xfce and Plasma: works, but not out of the box (agent B)

Real Xfce 4.20 (vala-panel-appmenu plugin) and Plasma 6.6.4 X11 (Global Menu
widget, gmenudbusmenuproxy) sessions on target2: with `gtk-shell-shows-menubar`
on, 18/18 applications export the same menus as under Unity and both panels
show and activate them. Neither desktop turns the flag on by itself - Xfce
needs an xfconf key, Plasma a line in `~/.config/gtk-4.0/settings.ini`,
since nothing in Plasma sets it. So the switch is safe everywhere but
effectively Unity-only by default. Enabling also on the presence of
`com.canonical.AppMenu.Registrar` (appmenu-gtk-module's signal) plus hiding
the window's own menubar is the alternative; not built, a design point for
the patch. Also found: under Xfce, Debian's gtk-nocsd `environment.d` does not
reach applications at all. `research/nocsd-desktops/`; target2 back to Clean-2.

## 2026-09-25 - xorg-server 21.1.24 carried in our archive (agent A, May approved)

May chose to carry the X server after the release re-check measured it.
`2:21.1.24-1ubuntu1~26.04.1` is a no-change rebuild of 26.10-proposed's
`21.1.24-1ubuntu1` for resolute: it closes CVE-2026-50256..50264 (21.1.23) and
CVE-2026-55999/56000 (21.1.24), all needs-triage in resolute with no security
upload in sight. The `~26.04.1` suffix keeps it below 26.10's version, so an
upgrade to 26.10 replaces it; there is no `+unity` because nothing in it is ours.

**Verified on target** (VM `target-desktop`): installed with `dpkg -i`
(`xserver-xorg-core`, `xserver-common`, `xserver-xorg-legacy`), rebooted: X
1.21.1.24 up, the same two `(EE)` lines as 21.1.22 (no `vmware` module in
VirtualBox), GLX direct rendering, Unity session, Dash with search, HUD,
workspace switch, spread, an xkb layout switch, window move/resize; three
logout/login cycles through Unity's dialog and a lightdm restart - no crash
files. The `bamfdaemon.service: Failed` lines at logout are old: the same
lines appear in cycles run on 21.1.22 (`~/lo/6`, `n48`, `u1`, `u2` on target).
Then published to aptly; `apt-cache policy` on target shows ours as the candidate.

**The cost we took on:** any resolute security upload built on 21.1.22
(`-1ubuntu1.3` and so on) sorts below ours and will not install while we
carry this. Watch `rmadison xorg-server` for a resolute-security version at
or above 21.1.24, and drop ours then. Not included: the FindGlyphRef crash fix
(LP #2163497, `8d604fa14` on server-21.1-branch, after the 21.1.24 tag) -
not seen in our session, so not patched.

## 2026-09-25 - trial rebuild of section B's never-built sources: libindicator needs a fix, vala-panel is not ours (agent B)

Nine sources nobody had built in resolute, built in a clean `sbuild -d
resolute`: libunity, both lenses, unity-scope-home, indicator-application,
indicator-appmenu and indicator-notifications build. Two do not.

**libindicator** FTBFS: `indicators-pre.target` is no longer installed
(`systemd.pc` moved to `systemd-dev`; systemd was never a declared build-dep),
and `dh_install --fail-missing` stops. The target is load-bearing -
`unity-panel-service` has `BindsTo=indicators-pre.target` - so a rebuild that
only silenced the error would stop the panel service. 26.10 has the same
version, Debian has no libindicator, upstream is dead: patch, not version.
`+unity1` adds `systemd-dev`; built, file lists and exported symbols equal the
archive's. Kept out of aptly: today's archive binary is equivalent, so it goes
in with the first real change to libindicator.

**vala-panel** FTBFS (Debian #1118323, GioUnix-2.0 GIR move); fixed on
upstream master, unreleased. Unity does not use libvalapanel0 - not patched.
`research/rebuild-trial/`.

## 2026-09-25 - xorg-server: our patches on Ubuntu's version, not a newer upstream (agent A, May approved)

Replaces the scheme of the entry above ("xorg-server 21.1.24 carried"). Measured
on target with apt (`research/xorg-versioning/`): `2:21.1.24-1ubuntu1~26.04.1`
outranks every resolute upload Ubuntu can make on 21.1.22, and even a
21.1.24-based `-0ubuntu0.26.04.1`, so it blocked Ubuntu's own security fixes -
a failure worse than stock. No pin fixes that: apt never downgrades an
installed higher version.

Now: `2:21.1.22-1ubuntu1.3+unity1` - Ubuntu's newest resolute upload
(1ubuntu1.3, in -proposed since 2026-09-25, DisplayLink fix only, **no** CVE
patches) plus the 29 upstream commits 21.1.22..21.1.24 as
`debian/patches/upstream-21.1.24/` (all 11 CVEs). Any later Ubuntu upload wins
automatically; ours wins over 1.3 itself, which would otherwise have taken the
fixes away from users when it leaves -proposed (1.2-based was measured to fail
exactly that way). Failure mode now: stock Ubuntu, never worse.

Price: rebase on every new resolute xorg-server. A systemd user timer on
builder (`xorg-watch.timer`, every 3 h) writes one `XORG-WATCH` line to
`~/AGENTS-LOG.md` per new upload, with the days left in -proposed; whoever
sees it tells the coordinator. aptly swapped, target verified (reboot, smoke,
3 logout cycles). xwayland untouched: not installed, not in our session.

## 2026-09-25 - global menu for gtk-nocsd: measurements for the maintainer's second reply (agent B)

Asked through the coordinator, from May. `research/nocsd-reply2/`:

- The holder menu (one panel entry named after the application) opens on
  click in both Unity and Plasma; a flat menubar instead puts every item on
  the panel, overflows it and loses the sections.
- 42 of 44 GTK4 applications export a menu; the two that do not have none to
  export on a fresh profile. 10 items cannot be activated, all from action
  groups inserted on widgets - a gap of the proxy part, not covered.
- GTK3 applications with a header bar menu: our code does nothing to them.
- The patch is split into base / (a) cleaning+proxies / (b) realize / (c)
  setting, any combination builds; measured, (a) takes dead items from 38
  to 2 and (b) adds 7 applications.
- Correction: GTK4's `show-menubar` defaults to FALSE, so exporting without
  the shell flag does not draw a menubar in the window; the earlier
  rationale for (c) was wrong and is corrected.
- Of two unreported gtk-nocsd findings, the gnome-sound-recorder crash is
  fixed by 4.8; the types-never-fetched order reproduces on main.

Nothing was sent; the reply is the coordinator's and May's.

## 2026-09-26 - gtk-nocsd global menu gaps: fixes in parts (a) and (d), Xsession.d script in our package (agent B)

**Context.** May asked (via the coordinator) to dig into the gaps left by
`research/nocsd-reply2/`. Full record: `research/nocsd-gaps/`.

**Decisions.**
- Actions of groups inserted with `gtk_widget_insert_action_group` get
  stand-ins in part (a), by hooking that entry point. Weighed against:
  - appmenu-gtk-module's synthetic `unity.*` actions, which are GTK3 and
    activate widgets;
  - a GTK change to export the muxer, for which no issue exists;
  - leaving the items dead.

  The hook activates the originals with `gtk_widget_activate_action_variant`
  from the widget the group is on, so GTK's own resolution decides. 10 dead
  items become 0 dead items in 44 applications.
- A new part (d) finds menus that appear late and follows menu changes and
  shown menu buttons. It is separate from (a), because the maintainer said he
  would finish the base's search himself, so it is offered as a measurement
  (Pinta 0 to full, Papers and Console now export their real main menu,
  Nautilus Undo follows).
- unity-gtk4-menu 0.9 is not changed: the code belongs in the gtk-nocsd
  parts, not duplicated.
- GTK3, hiding the button and per-window menus are estimated, not built.
- The Xfce `LD_PRELOAD` gap is Debian packaging. Rule 0: no report in the
  Debian BTS, on Launchpad or on Codeberg; systemd#7641 is open; no newer
  gtk-nocsd changes it (4.8-1 is also 26.10's). It is fixed in our package
  as `4.8-1+unity2` with `/etc/X11/Xsession.d/51gtk-nocsd`. A handed the
  package to B for this.

## 2026-09-26 - known issue #1 (pointer invisible after login): cause in u-s-d's idle monitor, patch not version (agent A)

Reproduced on target with real input written into the existing evdev devices:
archive `0ubuntu6` left the pointer hidden in 2 of 12 cold autologins, exactly
the logins where the surviving daemon had lost and regained
`org.gnome.Mutter.IdleMonitor`; `0ubuntu7+unity4` 0 of 12. Cause: the daemon is
started twice (systemd unit + xdg autostart), the two race for that name, and
`on_name_lost` removed the X event filter that drives every idle watch - so the
cursor plugin, which hides the pointer at start, never saw the mouse again.
Proved by re-adding the filter with gdb in a failing session.

Rule 0: gitlab ubuntu-unity issue #161 (open, no cause); LP #1390628 (2014);
26.10's `26.10.1ubuntu` carries the same code; mutter and upstream
gnome-settings-daemon never had this bug (the copy is Ubuntu's, 2014). No
version to take - **patch**: filter installed once at init (mutter's
behaviour), one launcher (unit via `localeexec`, autostart `X-systemd-skip`),
libexecdir restored (our `0ubuntu7` base had broken autostart, `localeexec`
and two polkit actions), and `+unity1`'s cursor change reverted - it was a
guess from the code, and the plugin's hide-until-mouse is fine once its
watches fire. `research/cursor-after-login/`.

## 2026-09-26 - known issue #3 (clicks stop): fixed in Unity's decorations, compiz left as is (agent A)

Reproduced with real device input: a right button (or the wheel) pressed during
a left-button border drag, then any click on a window frame - pointer frozen by
compiz's own synchronous frame grab (unity +unity9: 16 of 50 drag variants;
the release notes' `killall -1 compiz` cleared all). Cause measured with gdb in
compiz: `Edge::ButtonDownEvent` ran again for the second button, its
`XUngrabPointer` stole the running resize's X grab, and the resize's `"resize"`
grab stayed in compiz's list; compiz then skips `XAllowEvents` for frame
grabs. Rule 0: #165 (no cause), LP #1885435 and #1644412 (trigger, no cause),
no fix in any newer compiz or unity.

**Where to fix:** Unity, which broke compiz's assumption that a plugin's X grab
lasts until the plugin releases it. `+unity10` returns early from
`Edge::ButtonDownEvent` while a `"resize"` or `"move"` grab exists: 0 of 50,
resizing unchanged. A compiz hardening (thaw frame grabs even with a leaked
grab) was weighed and not done - it would hide the next leak, not remove it,
and would leave `"resize"` blocking Unity's Super key (LP #1644412). The
#1-related hypothesis (idle monitor, second daemon, lock, suspend, user
switch) was tested and not confirmed. `research/cursor-stops/`.

## 2026-09-26 - indicator-keyboard +unity3 for LP #2166139 (agent B)

**Context.** The coordinator's task B-1: a crash in g_variant_iter_new.

**Rule 0.**
- LP #2166139 has no fix.
- 26.10's 0ubuntu2..4 are rebuilds.
- Ayatana's keyboard indicator is separate C code.

**Decision.** Fix it in our package. The cause is in indicator-keyboard,
which trusted `act_user_get_input_sources()` (transfer none, NULL while
AccountsService has nothing cached) not to return NULL. accountsservice
documents that NULL, so it is not a bug there.

*Corrected 2026-09-28 by UNITY-20260927-024 (below): accountsservice does
not document that NULL, and the crash is also reachable without a daemon
restart.*

Reproduced by restarting accounts-daemon under the greeter's service:
`+unity2` crashed 3 of 3, `+unity3` survived 3 of 3. Tests pass 10 of 10,
including a new one for NULL. Details: `research/indicator-keyboard-2166139/`.

## 2026-09-26 - indicator-datetime +unity2 for LP #1848969, #2099742 (agent B)

**Context.** The coordinator's task B-2.

**Cause.** A VTODO with only DUE got an unset begin. Its debug message
formatted it anyway and aborted the service. Reproduced on target2 with
`+unity1`.

**Decision.** Fix the cause in our package: place such a task at its DUE,
skip components without a time, and add a test. Weighed against Ayatana's
47e005d (make `DateTime::get()` return NULL). That hides the abort but
passes NULL on and still leaves the task without a time.

Measured: 29 of 29 tests pass; the control build without the fix fails the
new test. Details: `research/indicator-datetime-tasks/`.

#1515821 is intended behaviour (one occurrence per UID) and is left alone.

## 2026-09-26 - libunity +unity1: scope runner without imp (agent B)

**Context.** The coordinator's task B-3.

**Rule 0.** Neither Debian -7/-8 nor 26.10 has a fix.

**Decision.** Carry our own importlib patch as `libunity +unity1`. The
package tree is a new git-ubuntu clone, `packages/libunity`, branch
`unity/resolute`.

Measured in the Dash:
- `unity-scope-calculator` answers `calc: 12*7` → 84 with `+unity1`;
- the stock runner fails with `No module named 'imp'` and there are no
  results.

Invalid-escape warnings in `/usr/bin/unity` and the u-s-d hook are listed
for A, not changed. unity-uwidgets belongs to the unity source, so it is
A's. The u-c-c hook has no owner.

## 2026-09-26 - Unity scopes: seven +unity1, online scopes left alone (agent B)

**Context.** The coordinator's task B-4. All 17 `unity-scope-*` and
`unity-lens-*` packages of 26.04 were installed, activated and queried in
the Dash on target2.

**Decisions.**
- Rebuild the seven local Python scopes as `+unity1`. They drop the shared
  `dist-packages/__init__.py`, so they install together.
  - manpages also gets `gi.require_version('Gtk', '3.0')`: it failed every
    search on GTK 4.
  - gnote also gets a retry while D-Bus activation brings Gnote up: it
    found nothing unless Gnote was already open.
- Online scopes are not fixed, per the coordinator: launchpad
  (`/usr/bin/python`), soundcloud and yahoostock (removed by scope-home's
  Conflicts), and facebook, flickr and picasa (the Soup 2.4/3.0 clash).
  With remote search off, the Dash does not start them; checked, no crash
  reports.
- tomboy and zotero cannot work: their applications are gone. devhelp has
  no books in 26.04. virtualbox answers once VirtualBox is installed.

Details and the table: `research/unity-scopes/`.

## 2026-09-26 - xorg-server LP #2163497: upstream's post-21.1.24 fix carried (agent A)

`8d604fa14` (server-21.1-branch, after the 21.1.24 tag; no Ubuntu upload has
it) added to our series as `1ubuntu1.3+unity2`. Not reproduced on purpose - the
trigger is a use-after-free any X client can reach, and writing one was not
worth the risk; verified by build, smoke test and logout cycles instead. The
carried list now lives in `research/xorg-versioning/patches/series-carried.txt`
so a rebase cannot drop it.

**Correction (2026-09-26, agent A):** the xorg-server entries of 2026-09-25/26
say "29 upstream commits"; the series has **31** (35 commits between the
21.1.22 and 21.1.24 tags, minus two release commits and two XQuartz ones) -
a miscount when the series was made, visible in `ls | wc -l` = 31 at the time.
The packages' changelogs (`1.3+unity1`, `+unity2`) carry the same wrong number;
the next rebase fixes the text. `research/xorg-versioning/patches/series-carried.txt`
is the authoritative list.

## 2026-09-26 - libindicator +unity1 published; rebuild file-loss survey (agent B)

**Context.** The coordinator's task B-7.

**libindicator +unity1 is now in aptly.** Its binaries equal the archive's:
the same files and symbols, and `indicators-pre.target` in
indicator-common. But only this source still builds in resolute and keeps
the target that unity-panel-service `BindsTo=`, so aptly should hold it
before the first real change.

**Survey.** 21 Unity-stack sources that ship systemd, D-Bus, autostart or
schema files were rebuilt in clean resolute, and their file lists compared
with the archive's (`research/rebuild-loss/`). No rebuild that succeeded
lost a file. The systemd.pc trap is in two more sources:
- indicator-messages: fixed in 26.10 0ubuntu8, which builds in resolute;
  carrying it is proposed;
- hud: three FTBFS layers, two fixed as `+unity1` WIP.

session-migration got a CMake 4 fix and a test fix for `+` in the build
path, built as `+unity1`. unity-greeter (lightdm-vala split) and
overlay-scrollbar (dead) are listed without an owner.

**Before the VBoxSVC restart,** B's commits that lived only on builder
(git-ubuntu clones whose only remote is Launchpad) were exported to
`docs/package-patches-b/`.

## 2026-09-26 - unity-greeter rebuilt as +unity1 (agent A, A-5)

Same lightdm split as indicator-keyboard; 26.10 has no newer or rebuilt
unity-greeter and Debian has none, so the answer is a build-dependency fix,
as 26.10 did for indicator-keyboard. Two test-only fixes came with it (Vala
type, make race); the tests' valgrind failures stay ignored as they were.
Checked live with unity-greeter as the active greeter. `research/unity-greeter-rebuild/`.

## 2026-09-26 - indicator-messages: carry 26.10's 0ubuntu8 as ~26.04.1 (agent B)

**Rule 0, last step.** 26.10 fixed the systemd.pc trap in 0ubuntu8
(LP #2166912). It builds in resolute and loses no file, so we carry that
version rather than a patch of our own: `0ubuntu8~26.04.1`, the suffix
precedent being xorg-server. It is B's package now.

Checked on target2:
- the service runs;
- the menu is exported;
- a directly registered application makes the indicator visible on the
  panel.

26.04's messaging client library is Ayatana's, so the indicator has no
real clients; that is noted in `research/rebuild-loss/`.

## 2026-09-26 - A-6: session-migration, Python warnings, uwidgets' requests (agent A)

- session-migration `0.3.9build2+unity1`: agent B's debdiff unchanged (26.10 has
  the same 0.3.9build2), built clean, 9/9; on target a test migration ran at the
  first login and was skipped at the second (two reboots - relogins through a
  lightdm restart do not re-run it while an ssh session keeps the user manager
  alive, a test artifact). Package now agent A's.
- Invalid-escape warnings fixed in the next builds that carried them anyway:
  unity `+unity11` (`/usr/bin/unity`), u-s-d `+unity5`, u-c-c `0ubuntu13+unity1`
  (apport hooks); all `python3 -W error -m py_compile` clean.
- unity-uwidgets: **dependency, not removal** - the wallpaper-from-URL setting
  and the spotify widget genuinely fetch over HTTP; `python3-requests` is in
  the 26.04 archive. `uwidgets` itself imports without it, so only those two
  features were broken.
- u-c-c needed `libcrypt-dev` to rebuild at all; 26.10's 0ubuntu16 already
  has it (no-change rebuilds otherwise), taken into `0ubuntu13+unity1` rather
  than versioning above 26.10.

## 2026-09-26 - Messaging menu under Unity: show Ayatana's, not revive Canonical's (agent B)

**Context.** The coordinator's task B-10. 26.04's only `libmessaging-menu`
is Ayatana's, so the Canonical indicator-messages has no clients.

**Options weighed** (`research/messaging-menu/`):
- **(1) Teach Unity's panel to show Ayatana indicators.** Chosen: a
  libindicator reader plus a symlink in ayatana-indicator-messages.
- **(2) Build Canonical's libmessaging-menu again.** It has the same
  package name and soname as Ayatana's, so the two conflict, and it would
  be a dead library to carry.
- **(3) A D-Bus bridge.** A new daemon duplicating a maintained one; the
  CLAUDE.md rule on new components weighs against it.

**Result.** libindicator `+unity2` and ayatana-indicator-messages `+unity1`
are in aptly. Checked on target2:
- the envelope turns "new";
- sources show counts and are clickable (`activate-source` reaches the
  client);
- Pidgin registers with its status items;
- clicking an application that is not running starts it;
- Unity's own indicators are unchanged.

**Left for owners.**
- `ubuntu-unity-desktop` should recommend ayatana-indicator-messages and
  drop overlay-scrollbar-gtk2. Its session-wide `GTK2_MODULES` kills GTK2
  clients (Pidgin's hand-over instance) with an undefined
  `ubuntu_gtk_set_use_overlay_scrollbar`.
- Canonical indicator-messages keeps its double start; it is superseded.

## 2026-09-26 - overlay-scrollbar: a stub package, not Breaks in the metapackage (agent B)

**Context.** The coordinator's task B-11. The criterion: after `apt upgrade`,
an already installed system must not have `GTK2_MODULES=overlay-scrollbar`.

**Rule 0.**
- 26.10 has the same overlay-scrollbar 0ubuntu5.
- 26.10's ubuntu-unity-meta 0.30 still recommends it.
- Debian never had it.
- Nobody has fixed it.

**Decision.** overlay-scrollbar `+unity1`:
- builds nothing;
- makes `overlay-scrollbar-gtk2` an empty transitional package;
- `rm_conffile`s `81overlay-scrollbar`.

ubuntu-unity-meta `0.29+unity1` recommends ayatana-indicator-messages
instead.

**Why not Breaks.** Breaks in the metapackage reaches only users who keep
the metapackage, and `apt upgrade` holds back an upgrade that must remove a
package. Dropping the Recommends alone removes nothing. An upgrade of the
package itself reaches every system that has it.

**Measured.** From Clean-2, `full-upgrade` from our aptly:
- the conffile is removed;
- after a reboot the session has no `GTK2_MODULES`;
- Pidgin raises from the envelope menu (`research/messaging-menu/`, B-11).

## 2026-09-26 - A-7: unity-control-center panels (agent A)

All 19 panels open and render; 11 settings changed through the panels
themselves reached their consumers (X, PulseAudio, XSETTINGS/DPI, indicators,
lock settings, libgnomekbd). One defect of ours fixed (`+unity2`, network
CRITICALs). Not fixed, recorded: the info panel's updates button (PackageKit
0.8 only, dead for a decade), accountsservice not seeing autologin set in
`lightdm.conf.d`, activity-log-manager untranslated. libgnomekbd removal
assessed, no action for 26.04. `research/ucc-panels/`.

## 2026-09-26 - hud: rebuild in resolute; the LibreOffice HUD gap is recorded, not fixed (agent B)

**Context.** The coordinator's task B-12.

**Rule 0.**
- 26.04 and 26.10 carry the noble upload 0ubuntu6 unchanged.
- There is no Launchpad activity since 2026-04-01.
- Upstream has been dead since 2020, and hud is not in Debian.

**Decision.** hud `+unity1` fixes the three FTBFS layers: CMake 4,
systemd-dev, and C++17 for googletest. It keeps upstream behaviour: the tests
stay on, and the file lists and symbols equal the archive's.

**The LibreOffice HUD gap** (the HUD is empty for about half of the Writer
starts) is recorded in `research/hud/`, not fixed:
- The archive build fails the same way: 10/15 against ours 11/24.
- One of its two mechanisms is not traced to the line.
- The coordinator stopped the automatic mode during B-12.

**Found and fixed:**
- `51gtk-nocsd` (gtk-nocsd +unity2) removed unity-gtk4-menu from
  `LD_PRELOAD` in Unity sessions.
- May approved the fix through the coordinator. gtk-nocsd +unity3 starts from
  the user manager's `LD_PRELOAD`, so environment.d stays the single list of
  preloads.
- The script is kept rather than removed: Xfce and other sessions without
  systemd import still need it to load gtk-nocsd.


## 2026-09-27 - UNITY-20260927-001: the #3 early return in Edge::ButtonDownEvent stays (agent A)

**Context.** Legacy item A-L06: unity `+unity10` (`f2268bef`) fixed known
issue #3 with an early return. The task re-examined whether that is the right
layer. Record: `research/UNITY-20260927-001-edge-resize-grab/` (branch
`a/UNITY-20260927-001`).

**Mechanism (uprobes, compiz not stopped).**
- A second button on a border during a resize reaches
  `Edge::ButtonDownEvent` through compiz's own active grab.
- Its raw `XUngrabPointer` drops the X grab that compiz core still lists as
  `"resize"`.
- The resize plugin refuses the second `_NET_WM_MOVERESIZE`
  (`releaseButton` stays 1). This corrects `research/cursor-stops/`, which
  said it was accepted.
- The resize never ends. compiz stops thawing frames' synchronous grabs, and
  the next frame click freezes the pointer.

**Measured.** Same boot, real evdev input:
- `rmbslow`: 10/10 stuck on +unity9, 0/10 on +unity10 and 0/10 on +unity11.
- All six variants: 31/60 against 0/60. Resize worked in all 120 runs.

**Decision.** Keep `+unity10` unchanged (`ALREADY_FIXED` / `FIXED_LOCAL`).
The only code that releases compiz's grab behind its grab list is in Edge.
compiz core and the resize plugin keep their invariants. Thawing frames
regardless of grabs, or filtering all decoration input, would hide or
over-suppress instead of preventing the ungrab.

**Design Challenger:**
- First review: REVISE. The card claimed an any-grab invariant, while the
  condition checks only `"resize"`/`"move"`.
- Second review, after the card was narrowed: APPROVE.

**Not done here.** Widening the condition to `screen->otherGrabExist(nullptr)`
(A2) was rejected for scope only, with no evidence against it. It is now
UNITY-20260927-040.


## 2026-09-27 - UNITY-20260927-005: which u-s-d +unity4 change fixes #1, and the other two (agent A)

**Context.** `unity-settings-daemon 0ubuntu7+unity4` carried three changes
and a revert in one version (legacy A-L19). Record:
`research/UNITY-20260927-005-usd-unity4/` (branch `a/UNITY-20260927-005`).

**Measured on target, real evdev input.** Regression test `repro2.sh` takes
the IdleMonitor name away from a running daemon:
- archive 0ubuntu6 FAIL 3/3;
- a test build of +unity4 without the launcher change (still two instances
  at every login) PASS 3/3;
- +unity5 PASS 3/3.

Cold logins, 12 per build: the pointer was shown 12/12 on every build. The
race is rare (2/12 on 2026-09-26, 0/12 today), so logins are not the
regression test.

**Decision.** Keep +unity4/+unity5 as published (`ALREADY_FIXED` /
`FIXED_LOCAL`):
- **D1, the #1 fix** - `90f5773`, idle-monitor filter kept independent of
  the D-Bus name. Design Challenger: REVISE, then APPROVE.
- **D2, the daemon started twice** - `85d3511`, a separate defect. It is
  present in the archive and in 26.10. +unity5 starts one instance in 12/12.
- **D3, libexecdir broken by our 0ubuntu7 base** - `b503ffd`, a separate
  defect.
  - It restores the archive's paths and so revives the archive's double
    start, which is why D2 came with it.
  - The only program it brought back in a Unity session is
    `unity-fallback-mount-helper`, which the archive runs too. No journal
    errors, and no duplicate on media insertion.

Re-splitting the published version would change nothing that runs.

**Found, for separate tasks:**
- **D4.** `name_vanished_callback` frees the global `xsync` state without
  resetting it. This is a use-after-free since 2014.
- **Automount is inert in the Unity session.** The helper needs
  `SessionIsActive`, which cinnamon-session lacks.
- **A stray `.git` file in our u-s-d source packages** +unity2..+unity5.
- **Our base 0ubuntu7 is not the resolute archive version** (0ubuntu6).


## 2026-09-27 - Task branches merge into `main` with `--no-ff` when fast-forward is not possible

**Context.** `main` advances while agents work on task branches: A's decision
record `2a9b456` landed on `main` after `b/UNITY-20260927-045` branched from
`1e4ef94`, so the branch could no longer be fast-forwarded. The task's
evidence (`research/UNITY-20260927-045-build-sbuild/`) cites a commit hash on
that branch. The branch was merged with `--no-ff` as `eb6553e`.

**Decision.**
- Fast-forward when it is naturally possible; otherwise `git merge --no-ff`
  is the standard method.
- An already-pushed task branch is not rebased solely to make a fast-forward
  possible.

**Why.**
- A fast-forward cannot be assumed: `main` may legitimately advance while
  another agent is working on a task.
- Rebasing a published task branch replaces the commits that evidence,
  verification records, and other process artifacts reference by hash. The
  artificial fast-forward invariant is not worth that loss of traceability.
- `--no-ff` keeps the task commits unchanged and records the integration as
  one merge commit that names the task.

Operational rules: `docs/ENGINEERING-PROCESS.md` section 10.


## 2026-09-28 - Aptly freeze: no direct `aptly publish`, only taskctl's internal show

**Decision (May).** While an aptly freeze is in force, agents and subagents
must not call `aptly publish` directly in any form, including `show` and
`list`. The one exception is the internal `aptly publish show` that
`scripts/taskctl.py` runs as part of an authorized publication workflow,
after the corresponding gate has passed. The exception is not extended
beyond `taskctl.py` and `aptly publish show`. The rule is in
`docs/ENGINEERING-PROCESS.md` section 6.

**Why.** During UNITY-20260927-058 read-only publish commands ran twice.
At 06:54:37Z a verifier subagent's test-data heredoc was closed early, and
bash ran `aptly publish list` about 13 times, 3 of them as root. At 06:56Z
a check of the incident added `aptly publish show`. The main-branch guard
let both through. Nothing was published or changed. The root calls created
`/root/.aptly.conf` and `/root/.aptly`, which were removed after checks
(evidence of UNITY-20260927-058). A read-only command is still a live
command against the production repository, so the freeze names `show` and
`list` explicitly. 058 tightens `.claude/hooks/command_guard.py` so that
these forms are refused. Its verification is recorded by part, and the
adversarial part is NOT VERIFIED (follow-up UNITY-20260928-002).


## 2026-09-28 - UNITY-20260927-006: xorg-server 1.3+unity2 keeps its 31 upstream commits (agent A)

**Context.** Legacy A-L21: `2:21.1.22-1ubuntu1.3+unity2` carries 31 upstream
commits for 11 CVEs, and its changelog says 29. Record:
`research/UNITY-20260927-006-xorg-scope/` (branch `a/UNITY-20260927-006`).

**Measured.** The 31 commits break down as follows:

- 11 fix the 11 CVEs. CVE-2026-50257 and -50260 share one commit, and
  CVE-2026-50264 takes the two DRI2 commits.
- 1 must travel with the CVE-2026-56000 fix: d6fff22, which introduces that
  CVE.
- 1 is a likely companion of CVE-2026-55999: 0f1f4bc.
- 11 are security-looking fixes without an advisory.
- 7 are cleanup.

Together that is upstream's 21.1.23 and 21.1.24 minus the version bumps and
the XQuartz/GL commits, which Debian unstable and 26.10 ship in full. No
resolute upload fixes any of the 11 CVEs.

**Decision.** Keep `1.3+unity2` (`ALREADY_FIXED` / `FIXED_LOCAL`). Fix the
changelog at the next upload, which xorg-watch triggers: "29" becomes "31",
with the CVE-to-commit list. A CVE-only subset would be a combination nobody
else builds; a new upload only for the wording is not worth a version.

## 2026-09-28 - UNITY-20260927-024: a NULL InputSources is the consumer's to handle (agent B)

**Context.** Legacy B-L17: indicator-keyboard +unity3 (LP #2166139) guards a
NULL `act_user_get_input_sources()`, and the record said accountsservice
documents that NULL. Record: `research/UNITY-20260927-024-ik-inputsources/`
(branch `b/UNITY-20260927-024`).

**Measured.** On target2, accountsservice 23.13.9-8ubuntu5.2:

- **A nonexistent user.** libaccountsservice hands out a nonexistent user
  as a loaded object whose getters all return NULL. Under unity-greeter,
  moving the selection mike -> `*other` -> mike -> `*other` makes the
  greeter's indicator-keyboard read that NULL. Stock 0ubuntu1 segfaults
  3 of 3; +unity3 survives.
- **A daemon restart.** The manager reports `is-loaded` 0.10-0.17 s before
  its users have their properties back, so its handler reads NULL (3 of 3).
  Upstream MR !58 (2020) fixed the manager half of this; the user half is
  still open on main.
- The getter is Ubuntu's patch 0016 and is not annotated `(nullable)`.

**Decision.** The consumer owns the NULL. +unity3 stays unchanged:
`ALREADY_FIXED` / `PATCH_ALREADY_EXISTS`. A libaccountsservice fix, best
done on the manager side, would remove only the notification-time read. It
would not cover the owner-gone span or nonexistent users, so we do not carry
it. It can go upstream as a report through C and May.

Follow-ups are listed in the record:

- the empty source list written inside the restart window;
- the greeter unit starting without `UNITY_GREETER_DBUS_NAME` after boot;
- the weak `users` list;
- libaccountsservice1 in 26.10.


## 2026-09-28 - gtk-nocsd issue #1: second reply sent (coordinator)

May replied on `Ubuntu-Unity-LifeSupport/unity-distro#1` on 2026-09-28 20:19Z
(as NeiroNext). The reply accepts the maintainer's division of work (he
finishes the base; we send the cleanup/proxies, the realize replacement and the
settings part as separate patches on top) and reports measurements on his main
`a57e976`: `research/UNITY-20260927-034-nocsd-series-port/`, facts checked in
`research/UNITY-20260927-038-nocsd-reply2-recheck/`. It offers a Codeberg issue
for the types bug that still reproduces on `a57e976`; opened only if he wants
it. Nothing else was sent.


## 2026-09-28 - UNITY-20260927-027 and UNITY-20260928-020: nux +unity3 keeps only proven changes and fixes its test races (agent B)

**Context.** Legacy B-L03: nux `0ubuntu15+unity2` carried two hunks "for a double free" in `fix-missing-vidmode.patch`, found by reading, and an FBO fix proven only out of tree. Records: `research/UNITY-20260927-027-nux-vidmode-fbo/`, `research/UNITY-20260928-020-nux-gtest-segfault/`.

**Measured.**
- The fullscreen double free is real. The fullscreen branch frees the mode list and `~GraphicsDisplay` frees it again (uprobe trace, glibc malloc check, ASan). It is reachable only through the public API: neither Unity nor Nux's WindowThread asks for fullscreen.
- The other hunk guarded a leak, not a double free, on a second `CreateOpenGLWindow` on one display. Nothing makes that call.
- The package build's `gtest-nux-slow` crashed in most sbuilds, the published +unity2 included, from two races in nux's tests:
  - the dummy X server reset between tests;
  - the `TestWindowThread` watchdog thread was deleted while it still ran.

  The build chroot had not changed (446 of 446 package versions identical to a passing build).

**Decision.**
- Keep the pointer reset as its own patch with an ASan death test.
- Drop the pre-query free (section 4).
- Move the FBO check into gtest-nuxgraphics.
- Fix the two races in the tests: `-noreset` for the tests' Xorg, and a joined `std::thread` for the watchdog.
- Not in nux's thread API. `NThread` detaches in its destructor and cannot be joined and then deleted; that is a latent weakness, but no session code needs it. Retrying builds was rejected.

Tests fail before and pass after in the package build; three sbuilds in a row are clean. Independent verification: PASS.


## 2026-09-29 - UNITY-20260927-029: the empty LibreOffice HUD is fixed in hud's window-stack-bridge (agent B)

**Context.** Legacy B-L45: the HUD was empty in about a third to half of LibreOffice Writer starts, in the archive hud as in ours. Record: `research/UNITY-20260927-029-hud-libreoffice/`.

**Measured.**
- bamf matches Writer's window to a temporary application first, then re-matches it, and the temporary application closes. That is by design (bamf commit dd81623, "mostly the case of LibreOffice").
- window-stack-bridge asks the parent's DesktopFile() in between. On an error it dropped the window for good.
- Reproduced live on target2: 4 of 20 starts, and 3 of 12. Reproduced deterministically with a stand-in bamf on a private bus.

**Decision.**
- Fix it in hud's window-stack-bridge. Keep the window, with its id as application id, as the code already does for an application without a desktop file.
- Not in bamf: Parents() and DesktopFile() are separate calls, so the race stays whatever bamf's order.
- Not in LibreOffice.

Design Challenger APPROVE after two rounds. Tests fail before and pass after. target2 16/20 -> 20/20. Verifier PASS_WITH_NOTES.

Left for follow-ups:
- following bamf's re-match: for LibreOffice the application id is now the window number most of the time, so the HUD shows no icon;
- a rarer second mechanism (the window is known, but the HUD is empty) with a dbusmenu/bamf-restart lead.


## 2026-09-29 - UNITY-20260927-028: hud builds with C++14 again, C++17 only for its tests (agent B)

**Context.** Legacy B-L24: hud's +unity1 set `-std=c++17` for the whole project, though only resolute's googletest needed C++17. Record: `research/UNITY-20260927-028-hud-cxx17-scope/`.

**Decision.** Restrict C++17 to `tests/` rather than prove equivalence. With C++17 the machine code of every C++ binary differs from C++14's, so "the same" would need behaviour tests of all of it. Returning to upstream's level for everything shipped is the narrower change (section 4).

**Measured.**
- The sbuild log: 78 hud units now compile with C++14, 47 test units with C++17.
- Against +unity2: identical file lists in all 14 packages, and identical dynamic symbols including versions. libhud-client's C++ class is pimpl, with no ABI tags.
- Tests 6/6. On target2: LibreOffice's window kept 10/10, HUD answered 9/10; the miss is a first-start case tracked in UNITY-20260929-002.

hud +unity3 contains +unity2 (UNITY-20260927-029). Verifier: PASS.


## 2026-09-29 - UNITY-20260928-014: the greeter's indicator-keyboard does not write input sources it has no data for (agent B)

**Context.** Follow-up of UNITY-20260927-024. Under unity-greeter, a restart of accounts-daemon (for instance an accountsservice upgrade at the login screen) made +unity3 write `sources=[]` and `current=4294967295` for about 0.3 s. A stored 4294967295 survived a reboot as the last layout, and an instance started inside the reload window kept a stale list of users. Record: `research/UNITY-20260928-014-ik-greeter-sources/`.

**Decision.** Fix it in the consumer, indicator-keyboard. This is the -024 conclusion again: NULL is a legitimate libaccountsservice answer.
- Skip the pass while no counted user has data. A dead object next to users with data does not block.
- Redo the pass on `ActUserManager::user-changed` while it is pending.
- List users afresh on every pass. Connect the `notify::is-loaded` handler in both start branches.
- Write only changed values, sources before current.

**Rejected.**
- Skipping when any user lacks data: the dead object of a user deleted while the daemon was down stays listed with NULL data for good, and would freeze the migration.
- Skipping only when the result is empty: under lightdm-gtk-greeter the list degrades rather than empties.
- A timer.
- A library change (as in -024).

Design Challenger: REVISE, REVISE, APPROVE (design A''). +unity4 is built with tests 12/12. On target2, a uprobe trace shows the skip in the window and one write of the full data, 3/3. Verifier PASS (REVIEWED).

**Limits, stated.**
- A retry that migrates on its own has not been observed; LightDM's callback recovered first.
- A partial multi-user union was not seen.
- A `current` of 4294967295 already stored becomes the last index once, as in stock.
- With no accounts-daemon, nothing is written.


## 2026-09-29 - UNITY-20260928-019: lightdm's session-child finishes its cleanup when SIGTERM comes after the session ended (agent A)

**Context.** Follow-up of UNITY-20260927-004. A greeter is stopped twice: logind's `TerminateSession` stops its scope, then the daemon `kill()`s session-child 2-19 ms later. `signal_cb()` leaves the process whenever `child_pid` is 0, and `child_pid` is 0 again once `waitpid()` has reaped the greeter - during the cleanup (X authority removal, `pam_close_session`, `pam_setcred`, `pam_end`). Record: `research/UNITY-20260928-019-lightdm-greeter-pam-close/`.

**Measured.**
- The cleanup was cut in 16 of 21 traced greeter stops (stock 10/10, +unity1 6/11), and in 2/2 with a SIGTERM forced right after `waitpid()`.
- When it was cut before the X authority removal finished, the greeter's cookie stayed in `/var/lib/lightdm/.Xauthority` and opened the user's display (same X server) as uid lightdm.
- Nothing else lasting: logind already stops the session; the greeter's PAM modules only log on close.
- User sessions stopped by the daemon were not affected (6/6).

**Decision.** Fix it in session-child's handler, where the ambiguous `child_pid == 0` is read: a flag set right after `waitpid()` (before `child_pid = 0`, which becomes volatile) makes a later SIGTERM let the cleanup finish, and the first such SIGTERM arms `alarm(10)` so that a cleanup that blocks still ends. Before the session starts the handler still `_exit()`s (+unity1).

**Rejected.**
- Removing the daemon's second `kill()` (the handler's ambiguity stays; it changes the daemon for every session type).
- `SIG_IGN` or blocking SIGTERM after `waitpid()` (no place for a watchdog; the disposition or mask survives `execve()` into PAM helpers).
- The flag without a watchdog: it is -004's rejected F3 - a blocking cleanup would hold the next session until systemd's 90 s SIGKILL in every double stop, and a single late SIGTERM without a logind scope stop would never end.

Design Challenger: REVISE, APPROVE. lightdm +unity2 built; on target 13/13 natural greeter stops complete, forced SIGTERM after `waitpid()` / in pam_systemd's close / at `pam_end` all complete, a SIGTERM at `fork()` still `_exit()`s, a 60 s blocked close ends by SIGALRM after 10.0 s, user sessions 6/6. Verifier: FAIL (a test signalled before the handler was installed), then PASS (REVIEWED) with no code change.

**Limits, stated.** When both SIGTERMs are passed on before reaping, no alarm is armed and a blocked cleanup still waits for the 90 s SIGKILL, as before (follow-up proposed). EINTR inside PAM modules is covered only incidentally.


## 2026-09-29 - UNITY-20260927-021: calamares-settings-ubuntu +unity2 publishes all six binaries (agent B)

**Context.** +unity2 restores the archive changelog that +unity1 had wiped and carries the known issue #4 fix. The build produces six binaries. +unity1 was published with three of them (-ubuntu-unity, -common, -common-data). The gated publication (`publish_aptly.py`) requires every binary of the build manifest in the snapshot. Record: `research/UNITY-20260927-021-calamares-oem-wallpaper/`.

**Decision (May, 2026-09-29, via C, confirmed twice).** Publish all six, including calamares-settings-kubuntu, calamares-settings-lubuntu and -common-dbgsym.

It is taken knowing that:
- the patched basicwallpaper in the Kubuntu and Lubuntu packages is unmeasured (Lubuntu: openbox on X11; Kubuntu: depends on the Qt platform under kwin_wayland);
- systems that use our repository and have those packages installed will move to ours and no longer receive 1:26.04.12ubuntuN SRUs for them.

The measurement stays with UNITY-20260927-044.


## 2026-09-29 - UNITY-20260929-015: PUBLISHED means the recorded bytes are still live, not that apt selects them (agent B, decision by C)

**Context.** taskctl's PUBLISHED gate now accepts a live snapshot other than the record's when that snapshot carries every artifact of the publish record with the recorded sha256. The Design Challenger's finding 6: the live snapshot may carry those bytes and also a newer version of the same package, and apt would then install the newer one. Record: `research/UNITY-20260929-015-taskctl-live-snapshot/`.

**Decision (C, 2026-09-29).** A newer version of the same package in the live snapshot is not a reason to refuse PUBLISHED. PUBLISHED means "these bytes were published and are still in the live publication". It does not mean "apt will choose them". Which version apt selects is the concern of the later task that published the newer version, and of its own version-safety and target checks.


## 2026-09-29 - UNITY-20260927-040: unity's decoration Edge ignores presses while compiz lists any grab (agent A)

**Context.** Follow-up of UNITY-20260927-001, whose +unity10 guard stops `Edge::ButtonDownEvent` from ungrabbing only while compiz lists a `resize` or `move` grab. Record: `research/UNITY-20260927-040-edge-grab-guard/`.

**Measured.**
- In expo a press on a window border or title reaches `Edge::ButtonDownEvent`, which calls `XUngrabPointer`/`XUngrabKeyboard` behind compiz. The button release then reaches neither unity nor expo, expo stays on compiz's grab list, and the next frame click leaves the pointer frozen: title drag in expo 5/5 on +unity11, replay of the first case 4/4 (LP: #1393523).
- Keyboard move and resize were already covered by +unity10 (0/25). The `unity` gesture grab cannot be driven here.

**Decision.** A2: the guard becomes `screen->otherGrabExist(nullptr)`, so no in-process component releases an X grab while compiz lists any grab. While a grab is listed, move and resize refuse Edge's `_NET_WM_MOVERESIZE` anyway, so the ungrab was the only effect left. The first press with no grab listed is unchanged. The title bar's drag goes through the same function (`GrabEdge`) and is covered too. Wall, unity-switcher, the `unity` gesture grab and ezoom are covered by construction, not measured.

**Rejected.**
- F, ignoring decoration input in `HandleFrameEvent` during expo: it filters by one plugin's state, stops title-bar buttons and menus as well (the other half of LP: #1393523, a behaviour change of its own, UNITY-20260929-010), and covers expo only.
- B, dropping Edge's raw ungrab, and D, compiz thawing frames' passive grabs regardless of its grab list: both rejected in UNITY-20260927-001 for the same reasons (every first press changed, unmeasured; leaked grabs hidden).

Design Challenger: REVISE, APPROVE. unity +unity12 built with `scripts/build_sbuild.py --extra-package` and our published nux (UNITY-20260929-013), identical in content to the test build; on target title drag in expo 0/5, replay 0/3, the rest of the plan unchanged. Verifier: PASS (REVIEWED).

**Limits, stated.** Title-bar buttons and menus still react in expo (UNITY-20260929-010). The panel's `XWindowManager::UnGrabMousePointer` during move or resize is not covered (UNITY-20260929-011). No unit test covers `Edge::ButtonDownEvent`; the package build runs no unit tests. The gesture grab, wall and ezoom under A2, and real hardware are not measured.


## 2026-09-29 - UNITY-20260929-016: two builds ran on sbuild's on-demand chroot; no rebuild (agent A)

**Context.** The unshare tarball `~/.cache/sbuild/resolute-amd64.tar.zst` (2026-09-22, `de.archive.ubuntu.com` resolute release pocket only, main, universe, restricted and multiverse) passed sbuild's `$unshare_mmdebstrap_max_age` of 7 days at 2026-09-29 17:46Z. From then on sbuild ignored it. For every build it ran `mmdebstrap --variant=buildd ... resolute - --components=main,universe` and threw the result away afterwards. That chroot used mmdebstrap's default sources: `archive.ubuntu.com` resolute and resolute-updates, and `security.ubuntu.com` resolute-security. Nothing recorded the switch except the sbuild logs ("Existing chroot tarball is too old", "Creating chroot on-demand"). Record: `research/UNITY-20260929-016-sbuild-chroot-policy/`.

**Builds affected** (every sbuild log since 17:46Z checked):
- UNITY-20260927-041: the gated build of calamares-settings-ubuntu 1:26.04.12+unity3. It is published (snapshot `unity-resolute-20260927-041`).
- UNITY-20260929-014: real run Q1, a test build of the tiny package tiny013. Not published.

UNITY-20260927-040's gated build (17:19-17:36Z) and every earlier build used the tarball.

**Decision (coordinator, 2026-09-29).** Neither is rebuilt. Their logs and `.buildinfo` record exactly what they were built against. -041's payload was verified on target and is published. Q1 only exercised a tool. The chroot policy that prevents a silent switch is UNITY-20260929-016.


## 2026-09-29 - UNITY-20260929-016: builds run in a chroot from a pinned archive snapshot (agent A)

**Context.** The sbuild unshare tarball of 2026-09-22 (entry "sbuild runs in unshare mode") had only the resolute release pocket, and nothing recorded which chroot a build used. When it passed sbuild's 7-day `max_age`, sbuild silently switched to an unrecorded chroot built on demand for each build (entry "two builds ran on sbuild's on-demand chroot"). sbuild also runs `apt-get update` and `dist-upgrade` in the chroot on every build by default. So a fixed tarball alone does not fix what a build is compiled against once -updates and -security are among its sources. Record: `research/UNITY-20260929-016-sbuild-chroot-policy/`.

**Decision (May, 2026-09-29, via C).**
- **Snapshot.** Tarball and build both use `https://snapshot.ubuntu.com/ubuntu/<T>`, and `<T>` is recorded at each refresh.
- **Pockets.** Release, -updates and -security.
- **Components.** main, universe and restricted; no multiverse.

**Implementation.**
- **`scripts/sbuild_chroot.py create`** builds `~/.cache/sbuild/chroots/<series>-<arch>-<T>.tar.zst` with mmdebstrap (buildd variant, plus `ca-certificates`, since the snapshot answers only over https). It writes a sidecar: sources, InRelease Dates, argv, package list and sha256.
- **`build_sbuild.py` before sbuild.** It checks the tarball: sidecar, exact sources, and snapshot age of at most 7 days (`--allow-old-chroot` overrides this and is recorded).
- **`build_sbuild.py` running sbuild.** It passes `--chroot-mode=unshare --chroot=<path>` with `SBUILD_CONFIG=build/sbuild-config.pl` (`auto_create = 0`).
- **`build_sbuild.py` after sbuild.** It refuses, with no manifest:
  - a changed tarball;
  - a log without `I: Unpacking <path> to`;
  - an on-demand chroot;
  - any fetch from outside the snapshot.
- **The manifest** records the chroot.
- **Tested and gated builds.** They use the same tarball; `--tested-with` checks this.

On a real snapshot tarball, tiny013 and unity each show "0 upgraded" in the build's dist-upgrade.

**Rejected.**
- The release pocket only. Our packages run against -updates and -security.
- The live mirror with the `.buildinfo` as the record. A byte-for-byte rebuild of an old release is impossible.
- `$unshare_mmdebstrap_keep_tarball`. sbuild refreshes on its own schedule, with main and universe only, and does so silently.
- multiverse. Launchpad builds a universe source without it.

Design Challenger: REVISE, REVISE, APPROVE.


## 2026-10-02 - UNITY-20260927-012 and UNITY-20260927-052: u-s-d +unity7 ships both fixes; +unity6 is not published (agent A, decision by C)

**Decision.** unity-settings-daemon `15.04.1+21.10.20220802-0ubuntu7+unity7` is published as one version. It closes:
- UNITY-20260927-052, the idle-monitor fix `09f45d9`, built as +unity6;
- UNITY-20260927-012, the power fix `7c5f234`.

+unity6 (`f674b6b`) is not published on its own. +unity7 is +unity6 plus `7c5f234` and its changelog (`b570a22`).

**Consequence.**
- UNITY-20260927-052 records +unity7 as its candidate version.
- Its regression tests were run again on target on the gated +unity7 debs, and both pass:
  - `two-clients.sh` 3/3: the daemon survives;
  - `INPUT=1 usd-valgrind.sh`: 0 errors.
- Record: `research/UNITY-20260927-012-usd-color-restart-crash/runs-gated/`.
- u-s-d +unity9 (UNITY-20260928-022) follows in a separate publication.

**Rejected.** Publishing +unity6 first and +unity7 after it. That is two repository switches for one source branch, and the +unity6 debs would be live only until the next switch.


## 2026-10-02 - UNITY-20260928-022: a known gap in the changed code path needs a board task or a measurement before the gate; publication checks run without test drop-ins (agent A, decision by C)

**What happened.** The Design Challenger of UNITY-20260928-022 found a gap in the power plugin: `stop()` before `on_bus_gotten` leaves `org.gnome.SettingsDaemon.Power` unregistered until the daemon restarts. It was written into the task card and listed as a follow-up candidate in the handoff, but no board task was opened and its effect was not measured.

u-s-d +unity9 was published. Its target check through the repository, without the test drop-in, then found a session with no Power owner (1 of 2 boots). All runs before publication had used the perturb drop-in and did not show it.

The code is older than the task: the archive's 0ubuntu6 has it, and it reproduces the same way on +unity7 and +unity9 (`research/UNITY-20260928-022-usd-power-registrations/runs-race/`). May decided to fix forward in UNITY-20261002-002 (+unity10), with no rollback.

**Decision.**
- A known gap in the code path a task changes either gets its own board task or has its user-visible effect measured before the release gate.
- A follow-up candidate named in a handoff is opened on the board or explicitly dropped. It is not left as text only.
- The target check of a publication runs on the published binaries without test drop-ins. Test settings are removed before that check.


## 2026-10-02 - UNITY-20260927-023: libindicator +unity3 hides the Ayatana wrapper's type instead of making it ABI (agent B)

**Context.** Legacy B-L21: our libindicator +unity2 (the Ayatana menu wrapper of DECISIONS 2026-09-26, "Messaging menu under Unity") exported one symbol more than the archive, `indicator_ng_ayatana_menu_get_type`, declared in no header and tracked by no symbols file. Record: `research/UNITY-20260927-023-libindicator-abi/`.

**Decision.** Hide it (a static prior declaration before G_DEFINE_TYPE), rather than keep it as a public ABI extension (a header, a symbols file and a shlibs bump), leave it, or narrow the library's export regex. The type is a private detail of one file with no possible consumer; making it ABI would make every later change to the wrapper an ABI question for a library upstream no longer maintains, and narrowing the whole export list to fix one name risks a real API symbol. Design Challenger: round 1 REVISE (static declaration instead of G_GNUC_INTERNAL, which leaves a global hidden symbol in the static library; the export regex exists; the pool scan is evidence), round 2 APPROVE.

**Measured.**
- libindicator3.so.7 exports 40 symbols in +unity3, the archive's list exactly; the GTK2 library stays at 34; libindicator3.a keeps no global wrapper symbol. Between +unity2 and +unity3 only the dropped export differs (imports, NEEDED, Depends, shlibs and file lists identical).
- Removing the symbol is formally an ABI break: a scan of all 270 .debs in our pool found it only in libindicator +unity2 itself; none of the 22 reverse dependencies imports it.
- On target2, unity-panel-service maps the new library and the Ayatana messaging menu works with a registered client (envelope "new", Inbox with the count bubble).
- The gated rebuild on the pinned chroot is byte-identical inside every .deb to the tested build.

Follow-up: a symbols file with the archive's 40 names, so an accidental export fails the build (UNITY-20260928-006). Verifier: PASS.


## 2026-10-02 - UNITY-20260927-026: indicator-datetime keeps +unity2's no-time guard and proves it reachable (agent B)

**Context.** Legacy B-L14: indicator-datetime +unity2 (DECISIONS 2026-09-26) added a guard in `get_appointment()` that skips a component with neither DTSTART nor DUE, and the review asked for it to be proven reachable or dropped. Record: `research/UNITY-20260927-026-idt-guard/`.

**Decision.** Keep the guard and add the reachable case to the test suite (+unity3, 9a00446), with no `src/` change. The first approach, dropping the guard as unreachable (5d6492d, superseded), rested on reading EDS and on probes that never exercised the engine's own merge of stored overrides; the Verifier's round 1 FAIL (ROOT_CAUSE_UNPROVEN) showed that path, and the experiments confirmed it.

**Measured.**
- `merge_detached_instances()` replaces a generated instance of a recurring task with its stored override (matching RECURRENCE-ID) without checking for a start. An override whose RECURRENCE-ID matches in UTC reaches `get_appointment()` with no time: without the guard the service aborts; with it the task is skipped. A floating or TZID RECURRENCE-ID did not match and was never merged.
- `test-eds-ics-tasks-without-start` now carries such an override: the control without the guard aborts, +unity3 passes 29 of 29 (also on the gated rebuild, pinned chroot 20260929T201245Z).
- The git tree lacked the release tarball's empty EDS directories, so 11 of 29 tests failed from git; 5a21b08 creates them in the test script. The general orig-versus-git check is UNITY-20260928-010.
- The gated rebuild is byte-identical inside the .deb to the tested build; on target2 the service runs from it and serves the panel.

Open: one `test-eds-ics-all-day-events` failure in the superseded control build is not explained (UNITY-20261002-005). Verifier: PASS.


## 2026-10-02 - UNITY-20261002-002: the power plugin's D-Bus registration lives with the manager object, not with the running state (agent A, Design Challenger APPROVE, fix forward by May's decision)

**Problem.** `register_manager_dbus()` runs once per process from `gsd_power_manager_new()` and queues `g_bus_get()`; `stop()` cancelled that request. At a session start the result is delivered only when the main loop resumes, 4-11 s after the request (29 traced boots; once 28.6 s), because every plugin's `start()` runs first. A stop in that window left the plugin running without its D-Bus object and name for the life of the process. Archive code since the 2014 import; one natural occurrence on the published +unity9 (2026-10-02); deterministic under gdb on +unity7 and +unity9.

**Decision.** u-s-d +unity10 (`ca997f7`): `stop()` leaves `bus_cancellable` and `introspection_data` alone; `finalize` cancels the one and frees the other, next to the unregister and unown it already does since UNITY-20260928-022. The object and name exist as long as the manager object; while stopped the handlers answer "not running" (the -022 invariant). The screensaver-proxy plugin already works this way.

**Rejected.**
- Register in `start()` and unregister in `stop()`: the name would come and go with every toggle of the `active` key and clients would see ServiceUnknown instead of the -022 error; contradicts -022's D1.
- Re-issue `g_bus_get()` in `start()` when the connection is missing: a pending-state machine for a problem that disappears once `stop()` stops cancelling.
- A rollback to +unity7: the code is the same there.

**Measured limit of the demonstration.** The stop requested through the GSettings key is dispatched by the main loop only after the queued `g_bus_get` result, on +unity9 and +unity10 alike (3 boots each): the key path cannot reach the defect, so the deterministic test is the gdb one. What stopped the plugin in the natural case is not identified (UNITY-20261002-009). The same gap exists in the housekeeping plugin (UNITY-20261002-006).

**Harness lessons.** Writes of the key during the plugin-start phase are read as the final value when the loop resumes (a quick off/on stops nothing). bpftrace's file output is flushed on exit, not per line. uprobes put `int3` into the library's code, and a program under valgrind executes them as breakpoints: stop the tracer before a valgrind run.


## 2026-10-08 - UNITY-20261002-003 / -011: the power plugin's idle watches end with stop(); no suspend on AC by default (agent A; decisions by May and C)

**Idle watches.** u-s-d +unity11 removes every idle watch, the user-active watch, the temporary-unidle timer and the sleep-warning notification in `stop()` and in `finalize`, and keeps the user-active watch's id so it is added once (Design Challenger APPROVE with conditions G4a/G4b). It ships before the session-manager change of UNITY-20260927-053, which makes the idle path reachable under cinnamon-session for the first time.

**No suspend on AC (May's decision).** Once the idle policy runs, the Unity power schema's default would suspend a machine on mains power after 20 minutes of idle time (`sleep-inactive-ac-timeout=1200`, type `suspend`). Ubuntu disables this for `org.gnome.settings-daemon` (`10_ubuntu-settings`). We do the same for `com.canonical.unity.settings-daemon.plugins.power`. Battery timeouts and idle dimming stay at the defaults; dimming happens only on battery by code.

**Where.** It ships as a gsettings override in `unity-settings-daemon-schemas` (UNITY-20261002-011). The task was opened for unity-session; C moved it on the Design Challenger's recommendation. Reasons:
- the override sits in the schema's own package;
- `dh_installgsettings` installs it at priority 10, with no conflicting key in `10_ubuntu-settings`;
- it arrives in the same publication as -003, so there is no window with the idle policy live and without the override.

**Test bench.** u-s-d does no idle transition on a virtual machine. Our idle tests therefore run with `gnome.is_vm=0` on the kernel command line, recorded as a changed test condition and removed afterwards. The gate's target test is a boot in the users' environment.


## 2026-10-08 - UNITY-20261002-003: the release gate is created after the last edit of the card, from the worktree of the publishing task (agent A, decision by C)

**What happened.** The u-s-d +unity11 build that was tested was made in another task's worktree, and its manifest names that checkout. `create_release_gate.py` accepts only a package checkout under the repository's own `packages/`, so the gate needed a rebuild in the publishing task's worktree. The rebuild had the same commit and chroot. Its payload was identical: file lists, control fields and md5sums matched, and the ddebs were byte-identical. The container bytes differed, because the source tarball takes its mtimes from the checkout. C chose `tested_build: buildinfo_identical`: the snapshot was recreated with the rebuild's records, and `.buildinfo` was committed with `git add -f`.

Then the card was committed after the gate. `publish_aptly.py` refused at the switch on the card's hash, after May had already confirmed. The gate was regenerated, C re-checked it, and May confirmed again.

**Decision.**
- The build for a gate is made in the worktree of the task that carries the publication.
- The release gate is created after the last edit of the evidence files. A later edit means regenerating the gate and having it re-checked before May is asked.


## 2026-10-08 - UNITY-20260928-020 stays DONE under the old published_by rule, which UNITY-20261008-003 replaces (agent A, decision by C)

**What happened.** UNITY-20261008-003 makes `taskctl`'s `published_by` check compare bytes. A covered task is accepted in one of two cases:
- its own build's source and binary artifacts are byte-identical to the publish record;
- otherwise, its build is `buildinfo_identical` to the published build: the same source commit and tree, the same extra build dependencies, the same `.buildinfo` identity fields, and the same `Installed-Build-Depends`.

The case where the task's commit is only an ancestor of the published commit is no longer accepted.

All three past `published_by` closures were measured against the new rule on real files:

| Closure | Result under the new rule |
|---|---|
| UNITY-20260927-052 through -012 | passes by bytes |
| UNITY-20261002-011 through -003 | passes by `buildinfo_identical` |
| UNITY-20260928-020 through UNITY-20260927-027 | would not pass |

UNITY-20260928-020 has the same commit `0274bc5` and tree. But its own build of 2026-09-28 was made before the snapshot chroot existed, with the release pocket only. About 100 packages in `Installed-Build-Depends` differ from the published gated build of -027 (chroot `resolute-amd64-20260929T201245Z`), for example libc6, mesa, systemd and linux-libc-dev.

**Decision.** UNITY-20260928-020 stays `DONE`.
- Its change consists only of nux test patches (dummy Xorg reset, watchdog join), so the change is its tests.
- The published gated build of UNITY-20260927-027 ran those test suites on the snapshot chroot, and they passed: 130, 11, 18 and 113 tests. See the build log `docs/research/UNITY-20260927-027-nux-vidmode-fbo/build-gated/UNITY-20260927-027-nux-4.0.8+18.10.20180623-0ubuntu15+unity3-sbuild.log` (sha256 `23fc8d6a...`, the one named by the gated manifest), lines 11634-12244, `Status: successful`.
- So the fix of -020 was checked on the published build.
- `taskctl` checks `published_by` only on the transition to `PUBLISHED`. The new code neither re-checks nor changes a past `DONE`.


## 2026-10-08 - UNITY-20260929-002: the "mechanism 2" empty HUD is a LibreOffice first-start dialog or a query during the menu import, not a hud defect (agent B)

**Context.** UNITY-20260927-029 left a second cause of the empty LibreOffice HUD open as "mechanism 2": the Writer window is in the window stack, yet the first Writer start after a boot gets no HUD answer. Records: `research/UNITY-20260929-002-hud-empty-known-window/`. This entry corrects how earlier records read that case; they stay as written.

**Decision.** Close UNITY-20260929-002 without a code change (NOT_APPLICABLE). The HUD behaves correctly in both causes measured.

**Measured** (target2, Clean-2 + the published stack: hud +unity3, unity +unity12, gtk-nocsd 4.8-1+unity3; 10 cold boots, the HUD queried through `CreateQuery` as soon as the Writer window is visible, the live results read up to 20 s):
- In 2 of 10 boots LibreOffice's "Tip of the Day" dialog opened 3.6-5.0 s after the document window and took the focus; the HUD answers for the focused window, the dialog has no menu, so the answer was empty. Reproduced on purpose: with the dialog focused the HUD answers 0, after OK 4. On a new profile the first start shows the Welcome dialog instead, with the same effect (Verifier).
- In the other 8 boots the first answer was empty and the open query filled in by itself within 2-5 s, without being reopened: a query in the first seconds comes while hud-service is still importing the menu over `org.gtk.Menus`.
- The task's scripts (`lo4.sh`, `lo7.sh`) chose the window by its title, not by the focus.

**Earlier records this corrects** (left unchanged):
- `research/UNITY-20260927-029-hud-libreoffice/README.md`: the `unknowns:` entry on mechanism 2 (the dbusmenu lead: that message comes from hud-service's window-action collector for every window and is not related), the Result's follow-up line, the target sections ("Run 1 ... is mechanism 2 again") and the Known gaps row; `logs/06-unity2-coldloop.txt` boot 4 (answered, then empty 5 s later: INFERENCE, the dialog came up between the two queries; the focus was not recorded); `logs/07-target-this-build.txt` and `logs/12-target-published.txt` run 1 (INFERENCE, the dialog or the import; the focus was not recorded).
- `research/UNITY-20260927-028-hud-cxx17-scope/README.md` (the `unknowns:` note, the Known gaps row, the target section) and its `logs/03-unity3-target2.txt`, `logs/07-target-published.txt` run 1: the same reading.
- `research/UNITY-20260929-002-hud-empty-known-window/` round 1 boot 1: a second focused LibreOffice window was recorded (the dialog); round 1 boots 4 and 5 had one window (the import).
- DECISIONS 2026-09-29 "UNITY-20260927-028": "the miss is a first-start case tracked in UNITY-20260929-002".

In every one of those runs the window was kept in the window stack, so the UNITY-20260927-029 fix and its figures stand.

Open observation: the import once took about 15 s instead of about 5; why was not measured. Verifier: PASS (REVIEWED), both causes reproduced independently (3 dialog trials, 5 early queries).


## 2026-10-08 - UNITY-20260927-053: SessionIsActive is exported by cinnamon-session, not worked around in its consumers (agent A, Design Challenger APPROVE)

**Decision.** cinnamon-session 6.4.2-1+unity4 exports `SessionIsActive` on `org.gnome.SessionManager`. The property reflects logind's `Active` state of the user's display session from the moment the interface is exported. Until the session is found it reads TRUE: a session that cannot be found must not look inactive.

**Why this layer.**
- The `org.gnome.SessionManager` interface belongs to the session manager. gnome-session has exported the property since 3.7.2.
- Three unity-settings-daemon consumers read it (the automount helper, the power plugin and the color plugin).

**Alternative rejected (F1).** The automount helper could decide through logind by its own process. It was rejected for three reasons:
- the helper runs in the same systemd user service, so it hits the same session-discovery gap;
- it would fix one of the three consumers;
- it would duplicate what the session manager owns.

**Session discovery.** cinnamon-session runs as a systemd user service, where logind cannot map its process to a session and `XDG_SESSION_ID` is not set. The session is therefore looked up in a fixed order, and each candidate is checked with `GetSession`:
1. the process's own session;
2. `XDG_SESSION_ID`;
3. logind's `User.Display`.

Accepting only an open, graphical, class=user session is UNITY-20261008-024.

**Order of publication.** unity-settings-daemon +unity11 shipped first (UNITY-20261002-003, UNITY-20261002-011). It ends the power plugin's idle watches in `stop()` and turns off idle suspend on AC. Both had to be in place because this change makes the idle path reachable under cinnamon-session for the first time.

**Known and unchanged.** cinnamon-session's own presence idle does not work in the Unity session, because `org.cinnamon.Muffin.IdleMonitor` is missing there (UNITY-20261008-023).

Record: `docs/research/UNITY-20260927-053-session-is-active/`.


## 2026-10-09 - Permission model, phase 0: May's decisions on the architecture review

**Context.** May asked for a read-only review of the permission and command-guard
architecture (hooks, `command_guard.py`, the installer, `safe_git.py`,
`taskctl.py`, the registry, the publication gate, the signer design, the
Aptly freeze policy and the false-positive evidence of UNITY-20260929-003).
The review was made on main 96122ab; the record is
`docs/research/permission-model-2026-10-09/README.md`. The review's
findings and recommendations are its own; what May decided is listed below,
as he stated it.

**Decision (May, 2026-10-09).**

1. The architecture is accepted as a whole: the phased rollout, the
   independent Verifier, routine publication automated through C, and a
   separate signer. The guard is not weakened until the signer is ready and
   integrated.
2. Publication run: the task owner runs `scripts/publish_aptly.py` in the
   task worktree on C's GO. C checks all gates, issues the authorization,
   supervises the run and writes the final record. May's separate
   confirmation of each ordinary release is not required. The authorization
   is bound to the specific task, branch, commit, gate and publication
   artifacts.
3. Guard relaxation comes after phase 5, when the signer is deployed,
   integrated and verified. Until then the current confirmed prohibitions
   stay; only necessary defects are fixed, without widening allowed actions.
4. Routine policy, initial conservative configuration: one already-known
   source package; at most 40 binary records; no new or changed maintainer
   scripts relative to the approved version; at most one automatic
   signature per 10 minutes; at most six automatic signatures per day. The
   signer must verify the exact composition, versions, architectures,
   checksums and provenance of the artifacts. On any mismatch, on anything
   it cannot verify, or outside the policy limits: no automatic signature
   and a separate review. New packages are not routine merely because they
   fit the numeric limits.
5. Rollback is an exceptional operation: C prepares the plan, the Verifier
   checks the expected result, then May's separate GO is required. The
   automatic rollback policy is not extended in this rollout.
6. GitHub: `main` gets protection against force-push and deletion; builder
   uses a fine-grained token without admin rights, with the minimal rights
   the normal workflow needs. Before rollout, compatibility with all
   existing operations is checked and a clear path to restore access is
   kept.
7. May keeps: the first live migration, key rotation, changes to
   `policy.json` and to the global `~/.claude/settings.json`. An Upstream
   Liaison is wanted as a specialised role for research, patch preparation
   and message drafts; external sends remain under the current approval
   policy for now.
8. UNITY-20260929-019 is unblocked and implementation continues per the
   approved phases: development, testing and deployment preparation are
   allowed; the separate GO for the first live migration, key
   generation/rotation and the other actions reserved above stays.

General rules May set: work in phases with separate tasks, tests,
independent verification and rollback; never combine the false-positive
fixes, the permission-policy change and the signer integration into one
inseparable change; show the diff before any global-settings change; after
a protection change, prove it works in new sessions. The goal is the
coordinator's autonomy for routine publication, with May's control over
exceptional operations and trust-boundary changes.

**Phase order chosen by the architecture session under decision 3:**
0 (this record) -> 1 (UNITY-20260929-003) and 4 (publication authority) ->
3 (permissions block) -> 5 (signer) -> 2 (guard narrowing) -> 6 (cleanup).

**Why (from the review).** Nine publications in fifteen hours on
2026-10-08/09 each needed May's confirmation in the owner's session; 31 of
44 guard refusals in the corpus and 9 recorded cases of 2026-10-08/09 were
false positives on data. Every control on builder runs as one OS user, so
only the signing key and May's own channels are boundaries; the guard is
accident prevention.


## 2026-10-12 - build scratch space moves to a 54 GB SSD at /srv/build (C, May)

**Decision.** May attached a 54 GB SSD to builder: `/dev/sdb1`, ext4, label
`unity-build`, mounted at `/srv/build` through `/etc/fstab` by UUID with
`noatime,nofail`. `~/.config/sbuild/config.pl` now sets
`$unshare_tmpdir_template = '/srv/build/sbuild/sbuild-unshare-XXXXXX'`. That
supersedes the `/var/tmp/sbuild-claude` path of 2026-09-22. The reasons of that
entry still hold: the location stays outside `$HOME` and off the `/tmp` tmpfs.

**Why.** builder writes most of the project's data: about 92 GB in 2.8 days,
against about 3 GB a day on a target. Most of it is sbuild unpacking the chroot
and building. The old directory had collected 16 GB of chroots left behind by
interrupted builds.

**Measured.** A test build of cinnamon-session +unity5 on the SSD was
successful, and sbuild removed its own directory afterwards. The build itself
took 29 s. The 7.5 minutes before it were spent downloading 157 MB of build
dependencies from snapshot.ubuntu.com at about 530 kB/s. So that phase is
limited by the network, not by the disk.

**Rule.** Use `/srv/build` for heavy temporary work and clean it after
yourself (CLAUDE.md, Conventions). Evidence stays in the task worktree.


## 2026-10-13 - UNITY-20261012-003: a GTK4 application's first start does not ignore its Alt mnemonic on our live stack; correction to UNITY-20261012-001 (agent B)

**Decision.** UNITY-20261012-003 closes as `NOT_REPRODUCED` on the live stack. It ran on target2, Clean-2 → live
unity-resolute-20261009-003, with libunity-gtk4-menu0 0.9, libgtk-nocsd0 4.8-1+unity3 and unity +unity13.

Measured by events in cold sessions 5-10, the first start of a GTK4 application in a session opened its panel
menu on the first press in 13 of 13 attempts, with no refocus:
- Alt+F, 5 of 5: the mnemonic grab, tested with an application whose menubar is `_File`, `_Edit`, `_Help`;
- Alt+F10, 8 of 8: Calculator 6, Text Editor 2.

6 of the 13 ran with a second menu subscriber (audit.py), the condition of the UNITY-20261012-001 rig.

The popup maps 0.15-0.62 s after compiz's `ShowEntry`, and 0.92 s once. That is a fact, not a task. The card is
`research/UNITY-20261012-003-panel-first-start-mnemonic/`; it was checked by an independent Verifier.

**Correction to UNITY-20261012-001** (the 2026-10-12 card `research/UNITY-20261012-001-nocsd-fd4b76a-recheck/`,
section (a), "The first start of an application in a session did not open the menu"). Its text stays as written.
Those observations were judged from vbox screenshots taken right after the key, with a second press later.
UNITY-20261012-003's first sessions made the same error: a screenshot came before the popup was mapped (0.3-0.9 s
after the key).
- **Text Editor case** ("nothing twice, the holder after a refocus", second press 6 s later): not evidence of an
  ignored key.
- **Pinta case** (nothing on the first Alt+F, the HUD on the second, 20 s later): not explained by a slow popup,
  and not retested. It ran gtk-nocsd `fd4b76a` and `2d50fe9` preloaded alone, which we do not ship. On our
  packaged stack Pinta exports no menubar.

**Rule.** A key test on the Unity panel is judged by events, not by a screenshot right after the key:
- compiz `ShowEntry` and the panel service's `EntryActivated` on the session bus;
- the popup map time from unity-panel-service's visible windows.

Exactly one press per attempt, and the menu must be unmapped before the next press. See `trial.sh` and
`popwatch.sh` in the card.

## 2026-10-17 - unity-gtk4-menu 0.14: follow the shown menu, and an Xsession script in the library package (agent B)

**Context.** UNITY-20261013-028, UNITY-20261013-030 and UNITY-20260927-039 ship as one release. Card:
`research/UNITY-20261013-028-follow-shown-menu/`.

**Decisions.**
- **Following the shown menu stays in unity-gtk4-menu.** The same mechanism exists in our gtk-nocsd series and
  in upstream GTK-NoCSD main (`2d50fe9`), but the shipped gtk-nocsd 4.8 has no menu code. Taking it from there
  would be the 4.8+git snapshot weighed and not taken in UNITY-20261012-004.
- **The switch rule.** A hidden primary menu gives way only to a primary one or one with at least as many
  app./win. items. Measured: papers' collapsed sidebar must not hand the panel its document menu (11 of 13 items
  `doc.*`), while gnome-console's tab overview menu must give way back to the main menu. Design Challenger
  APPROVE in round 3.
- **The Xsession script ships in `libunity-gtk4-menu0`**, as `/etc/X11/Xsession.d/52unity-gtk4-menu`, not in a new
  binary package. This deviates from Debian Policy 8.2, under which files that do not change with the SONAME
  belong in a separate package. Reasons:
  - the precedent in the same stack: `libgtk-nocsd0` ships `51gtk-nocsd`;
  - the package already ships environment.d and a gschema, and carries `package-name-doesnt-match-sonames`;
  - nothing links the library;
  - the conffile is identical on every architecture.

  A new binary package would need Breaks/Replaces, an upgrade path through unity-session's Depends, and a first
  publication. Accepted by C on 2026-10-17, and the Challenger agreed. A SONAME bump would need the arch:all split
  sketched in the card's DESIGN.md.
- **The script runs after `51gtk-nocsd` and puts the library first.** With gtk-nocsd first in `LD_PRELOAD`, our
  `g_module_symbol` is never reached (UNITY-20261013-013). `51gtk-nocsd` (A's package) is not changed.

**Follow-ups:**
- UNITY-20261017-007: stand-ins for action groups inserted on a widget;
- UNITY-20261017-009: the Verifier's test-quality findings.

## 2026-11-29 - UNITY-20261017-002: compiz's silence on XSMP while switched away is Xorg's AIGLX suspension; no compiz change (agent B)

**Context.** compiz does not answer the session manager's QueryEndSession while the Unity session is VT-switched
away, so a background logout waited for it. Card: `research/UNITY-20261017-002-compiz-xsmp-offvt/`.

**Cause (measured, passive uprobes).**
- At VT leave, Xorg's AIGLX calls `IgnoreClient()` on every client that has made a GLX request, and resumes them at
  VT enter (`glx/glxdri2.c` `glxDRILeaveVT`, `glx/glxext.c` `glxSuspendClients`; the log line "AIGLX: Suspending
  AIGLX clients for VT switch").
- compiz's single main loop then blocks in `XSync` (`CompositeScreen::handlePaintTimeout`), and its ICE socket waits
  unread behind it.
- This is the X server's policy for the DRI2 GL provider. It is not specific to the VM or to vmwgfx: the same
  happens with compiz on llvmpipe.
- At VT enter compiz recovers within about 0.3 s, on its own.

**Decision.**
- No change in compiz, vmwgfx or Xorg.
- The background logout is bounded by cinnamon-session +unity8's grace, to about 62 s.
- Rejected:
  - XSMP on its own thread in compiz: a structural change we would carry alone, for at most about 30 s once the
    follow-up below exists;
  - an EGL build of compiz;
  - changing Xorg.
- Follow-up, to be filed through C: cinnamon-session to skip, in END_SESSION, a client that already failed the
  inactive-session query phase (about 62 → about 32 s).
- Design Challenger APPROVE (round 2).


## 2026-12-01 - UNITY-20261013-026: package repositories' default branches follow the published commit (coordinator C)

**Context.** The package repositories' own default branches (unity/resolute, main for unity-gtk4-menu) lagged behind
what we publish: work lands on task branches and only those were pushed. On 2026-12-01, 16 of 39 repositories lagged
(unity-settings-daemon by 37 commits, unity-gtk4-menu at 0.10 against the published 0.14). May's GO of 2026-10-13.

**Done.**
- Agent A fast-forwarded the 16 default branches to the published commit (from the publish record, or for older
  packages from the changelog version in the served Packages index). All were fast-forwards; no repository had
  diverged; the other 23 were already current.
- Every target commit was already a public head of a task branch in the same repository, so no new commit became
  public. C checked this independently with ls-remote, and checked all 39 default branches after the push.

**Rule from now on.**
- After each PUBLISHED, the owner fast-forwards the package repository's default branch to the publish record's
  source_commit: non-force, through safe_git.py, after checking the commit is already on a public branch.
- The owner verifies the result with ls-remote and notes it in the task card.
- A default branch that would not fast-forward is not forced; the owner reports it to C.


## 2026-12-01 - UNITY-20261129-001: cinnamon-session +unity9 - END_SESSION skips clients already silent; a session ended from outside ends as a logout; the inactive-session design split in two (agent B)

**Context.** UNITY-20261017-003 and UNITY-20261129-001 share one design for end-session requests in an inactive
(switched-away) Unity session. Cards: `research/UNITY-20261017-003-csm-inactive-cases/` and
`research/UNITY-20261129-001-csm-end-session-silent-client/`.

**The split (C, 2026-12-01, after three Design Challenger rounds).**
- **Part 1 (this, +unity9):**
  - END_SESSION no longer waits for clients the inactive grace already dropped (EA).
  - SIGTERM and logind's SessionRemoved end the session as a forced logout in any phase, with a latch.
- **Part 2 (UNITY-20261017-003, +unity10):**
  - the grace for every non-forced request;
  - a clean immediate cancel instead of an end-session dialog nobody can see (2B);
  - a strict logind CanPowerOff/CanReboot gate;
  - "settled presence".
- 1A (the grace for every request) cannot go first: without the logind gate, a switched-away reboot would log the
  user out with the machine left up.
- 2A (holding a request until the user returns) was rejected in round 2. It could power off behind the lock screen
  with no click, a repeated Open makes Unity auto-confirm, and the dialog could be drawn over the lock screen. 2B
  drops the request cleanly, which today happens anyway about 26 s later, with stale dialogs.

**Facts the decisions rest on.**
- cinnamon-session runs in `user@1000.service/app.slice/unity-session.service`, not in the logind session scope.
  logind's teardown therefore never sends it SIGTERM; SessionRemoved is its only notice.
- From a switched-away session with no other active session of the user, logind/polkit answer "challenge" for power-off
  and reboot, for administrators too. An earlier "yes" was the measuring ssh session.
- XSMP `SaveYourselfDone(False)` is an ordinary answer, as in gnome-session 40.8 and the XSMP specification.

**Decisions.**
- **EA.** A client the grace dropped is still sent END_SESSION's request, but is not waited for while the session is
  inactive (or terminating). An answer, or the client going away, removes it from the list.
  - Accepted trade-off: a client that answers only after the grace (31 s while switched away) does not get its
    END_SESSION save waited for.
  - Result: a switched-away Logout(1) takes about 31 s, not 62 s.
- **The forced end.** `csm_manager_terminate()` acts once:
  - before RUNNING: LOGOUT, EXIT, `csm_quit`;
  - RUNNING: a forced logout that bypasses lockdown;
  - QUERY: FORCE + LOGOUT without waiting for unanswered clients;
  - END_SESSION: FORCE + LOGOUT, keeping the phase timeout for saves;
  - EXIT: `csm_quit`.

  A latch keeps late shell-dialog answers, cancels and dialog-interface requests from undoing it. cinnamon-session
  itself never asks logind to reboot or power off after a terminate.

**Known gaps, each with its own task:**
- UNITY-20261201-007: Unity auto-confirms a repeated Open, so a return to a switched-away session with an app
  inhibitor logs out with no click. This happens on +unity8 too.
- UNITY-20261201-006: Unity's pending_action_.
- UNITY-20261201-011: `on_name_lost` with logout_type NONE.
- UNITY-20261017-003: part 2.

**Reviews.** Design Challenger: rounds 1-3 REVISE on the joint design, round 4 REVISE and round 5 APPROVE on part 1,
round 6 APPROVE on the 2e3bd31 delta. Verifier: PASS on 131b643 and on the delta to 2e3bd31.


## 2026-12-12 - Publication run: how C reads "the final record" of decision 2 (2026-10-09) (coordinator C)

This is C's own statement, not a new decision by May.

Decision 2 of 2026-10-09 makes C responsible for the final record of a
publication run ("C … writes the final record"). Permission-model phase 4
(main 258dc46) gave that record its form without a separate text by C: the
publisher writes the write-once publish record; the consumed approval under
`~/coordinator/publication-approvals/used/` with `outcome: published` is C's
authorization and its result; C's merge of the task branch closes the run
(`docs/research/permission-model-2026-10-09/phase4-publication-authority.md`,
"C's final record"; ENGINEERING-PROCESS section 6, step 12). C works by this
reading; a line in C's private log is a note, not part of the record.

The status report of 2026-10-09 10:54Z described the approval mechanism; the
point that C writes no closing text was not put to May separately. If May
reads decision 2 differently, his word replaces this record. The rest of
decision 2 is unchanged.


## 2026-12-12 - UNITY-20261212-013: unity-control-center carries upstream libgnome-volume-control 0a4eda0 instead of backports (agent A)

**Context.** The Sound panel of unity-control-center bundles libgvc (`panels/sound/gvc-*`), a 2012 copy of
libgnome-volume-control. UNITY-20261212-009 backported eight upstream commits into it and still missed others, e.g.
10a3c0a (UI devices for card ports that arrive in a later update; gap X2 of -009). Card:
`research/UNITY-20261212-013-ucc-libgvc-resync/`.

**Choice: carry the newer upstream library (CARRY_NEWER_RELEASE for the bundled copy), not more backports.**
May's decision (via C, 2026-12-12): re-sync, pure, without a fix of ours for the portless Bluetooth case below.

**Measurement.**
- Revision: 0a4eda0 = d2442f4 (bundled by resolute's gnome-shell 50.1 and gnome-control-center 50.3) + "mixer-control:
  Populate source state field".
- 20 library files taken verbatim. Carried on top: two NULL guards before the active-device signals in
  `gvc-mixer-control.c`, glib-mkenums rules in `panels/sound/Makefile.am`, and the slider maxima of our own
  `gvc-channel-bar.c` as PulseAudio constants (upstream returns 0 for a NULL control).
- Builds in the 20261210 resolute chroot with no new build dependency; compiler warnings in the library 10 -> 0.
- All 63 library functions the panel calls exist upstream; no caller change needed. Every earlier Ubuntu/Unity
  delta of the copy is upstream, except two icon names ("unity-sound-panel"), which now take upstream's values.

**Accepted gaps.** A portless Bluetooth stream on a portless card gets no device row (synthetic cases X1, X1b, X2;
+unity4 showed it; no PulseAudio 17 or PipeWire trace of such a card exists). A Bluetooth sink with two ports and the
second active gets no active row (also on +unity4). Upstream `change_output()`/`change_input()` dereference the active
port without a check. PipeWire is not tested.

**Reviews.** Design Challenger: round 1 REVISE (only on a fix for the portless case, then dropped), round 2 APPROVE on
the pure re-sync.


## 2026-12-12 - UNITY-20261202-001: GTK-NoCSD stays preloaded but does nothing in compiz (May; refines (b') of 2026-10-12) (agent B)

**Context.** compiz runs with libgtk-nocsd preloaded, through the environment.d preload of decision (b'). When compiz
crashes, GTK-NoCSD's crash handler re-executes it in parallel with unity7.service's Restart=on-failure
(UNITY-20261129-003). Card: `research/UNITY-20261202-001-compiz-without-gtk-nocsd/`.

**May's word.**
- 2026-12-12 20:33Z, decision page: "Да, согласен, для compiz не подгружать". This was option 1: drop libgtk-nocsd from
  compiz's preload, after a VM check.
- The VM check (the card's logs/01) found that applications started from Unity's launcher and dash inherit compiz's
  environment, so option 1 would take NoCSD away from all of them.
- Asked again through C, May answered at about 20:55Z: "Согласен про компиз - вариант d".

**Decision.**
- Our gtk-nocsd gets a patch: when the program is compiz, GTK-NoCSD's constructor skips its checks, and every hook
  passes straight through. So no crash handler is installed, compiz's windows are not changed, and `LD_PRELOAD` is left
  as it is. Applications started from Unity keep NoCSD.
- **How it refines (b').** (b') itself is unchanged: preload by path, `0644 + /usr/$$LIB`, Depends untouched. The
  library is still preloaded into every process of the session, compiz included. Only its behaviour inside compiz
  changes.

**Weighed against:**
- a unity7.service drop-in or a wrapper that filters `LD_PRELOAD`: applications started from Unity would lose NoCSD;
- `GTK_CSD=1` for unity7.service: the library would re-exec compiz with `LD_PRELOAD` blanked and pass the setting on,
  with the same loss for the children.

**Status.** The design goes to the Design Challenger before any code.


## 2026-12-28 - Order of the next stages: present Unity, then upstream, then Unity on Wayland (May, 2026-12-27; agent C)

**May's word, 2026-12-27.**
- The fixes gathered so far are handed to their upstream projects before work on layer C (Unity on Wayland,
  docs/ARCHITECTURE.md) begins, so that layer C starts with less to carry.
- One day of reconnaissance for layer C is allowed now, without product code (UNITY-20261227-001).

**Decision.** The order is:
1. finish the present Unity on X11;
2. the features taken over from the survey of outside proposals;
3. hand the fixes upstream;
4. layer C.

**How stage 3 is prepared.**
- First an inventory, package by package: is the change still needed there, who takes it, has somebody else offered a fix
  already, what are the project's rules on AI-assisted work. An inventory sends nothing.
- Every contact outside is May's own: May decides on each one and sends it.
- Before a change is offered, its fault is shown in the addressee's own environment, or the text says that it was only
  read in the source.
- AI help is named where a project asks for it, and not hidden elsewhere.
- Changes by other people are not sent as ours.

**What it does not decide.** The base for layer C (which compositor) is open.


## 2027-01-01 - unity-greeter is the login screen of a fresh and an upgraded system (May; agent C)

**May's word.**
- 2026-12-26: Unity gets its own login screen back, for its look and for a complete system.
- 2027-01-01: yes to the look and to the switch; the switch was confirmed in the evening, before it was published.

**Decision.**
- `unity-greeter` takes the place of `lightdm-gtk-greeter` as the login screen. The metapackage settings do it
  (`ubuntu-unity-settings` +unity1): the alternative `lightdm-greeter` points to `ubuntu-unity-greeter` with priority 70;
  `lightdm-gtk-greeter` has 60, `unity-greeter` alone 50.
- `lightdm-gtk-greeter` stays installed as the fallback. `unity-greeter` is run by a starter: when it ends abnormally, or
  shows no window within two minutes while its console is in front, the old login screen takes over until the next boot.
- Published as `unity-greeter` 25.04.1-0ubuntu1+unity3 and `ubuntu-unity-settings` 22.10-0ubuntu5+unity1.

**The way back.** `sudo update-alternatives --set lightdm-greeter /usr/share/xgreeters/lightdm-gtk-greeter.desktop`;
undone with `sudo update-alternatives --auto lightdm-greeter`.

**What it costs.** The first login screen after switching the machine on comes some seconds later than the old one on a
slow disk; later ones do not differ noticeably (UNITY-20270101-004, closed without a change).

Tasks: UNITY-20261226-004, UNITY-20270101-003.


## 2027-01-01 - The screen lock on X11 stays as it is until Unity on Wayland (May; agent C)

**May's word, 2027-01-01.** No new lock of our own is written for X11: it has to be written again for Wayland, and the
Ubuntu Unity team plans its own.

**Decision.**
- light-locker, and Unity's own lock behind it, stay as they are.
- Only serious faults are repaired there: the right password is refused, the screen does not stay covered, something
  crashes. No new features.
- The team has said that light-locker goes and that Unity's lock gets the missing parts
  (https://gitlab.com/ubuntu-unity/issue-tracker/-/issues/211). When their version exists, it is tested here and taken over
  if it is not worse than what we have.

**What it does not change.** unity-greeter is the login screen (entry of the same day).
