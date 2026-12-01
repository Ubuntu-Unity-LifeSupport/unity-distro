# UNITY-20261002-006: unity-settings-daemon +unity17 (plugin stop/start, D-Bus registrations, automount gating)

Agent A, target `target-desktop`. One build carrying nine board tasks:
- UNITY-20261002-006 (carrier, housekeeping);
- UNITY-20260928-023 and UNITY-20261008-007 (screensaver-proxy);
- UNITY-20261002-004 (power);
- UNITY-20261002-007 (xrandr);
- UNITY-20260928-011 (idle-monitor);
- UNITY-20261008-021, UNITY-20261012-010 and UNITY-20261013-014 (automount).

Three smaller defects found in the same files are folded into their commits (coordinator decision, 2026-11-29).
UNITY-20261017-006 (ActiveChanged on org.freedesktop.ScreenSaver) stays separate.

## What was wrong

- **Plugin stop and start.** Several plugins did not survive a stop and start of their `active` key, or a manager
  finalized early:
  - housekeeping cancelled its own D-Bus registration when stopped before the bus arrived, and never unregistered;
  - xrandr released its name without unregistering its object and kept a stale name id;
  - screensaver-proxy never unregistered its objects. While stopped it kept org.freedesktop.ScreenSaver and dropped
    its inhibitor cookies without Uninhibit;
  - power kept its logind signal connected after stop(). A late PrepareForSleep then reached backlight code with no
    screen object (NULL dereference).
- **The bus callback.** In screensaver-proxy, housekeeping and xrandr, `on_bus_gotten` read the manager before
  `g_bus_get_finish`, so a callback after a cancel could touch a freed manager.
- **screensaver-proxy and the session manager.** Inhibit/UnInhibit without a session manager passed a NULL reply
  to `g_variant_get` and stored an uninitialised cookie.
- **idle-monitor.** Through org.gnome.Mutter.IdleMonitor, any client could remove any watch id, including other
  clients' watches and the plugins' own (cursor, power dim).
- **automount.**
  - It took the session's activity from the session manager's SessionIsActive and ignored invalidation.
  - Volumes present at start-up were mounted without waiting for an active session.
  - A test waited a fixed 200 ms.
- **Folded fixes:**
  - housekeeping `gsd_ldsm_clean` left `settings` and `ignore_paths` dangling, a use-after-free on stop then start
    with a user ignore-paths;
  - xrandr freed the touchscreen name without clearing it or its id;
  - the screensaver-proxy Uninhibit on stop above.

## What is fixed

| package | version | change |
|---|---|---|
| unity-settings-daemon | 15.04.1+21.10.20220802-0ubuntu7+unity17 | Commits `5e14f9a`..`c4d23f4` on the published +unity16 (`82e9267`), branch `a/UNITY-20261002-006`. |

- `on_bus_gotten` calls `g_bus_get_finish` first and returns on cancel, without touching the manager. This follows
  gnome-settings-daemon 97a95f00.
  - screensaver-proxy and housekeeping cancel their bus request only in finalize;
  - xrandr cancels it in stop(), as before.
- housekeeping (`cf00735`) keeps its D-Bus registration across stop() and unregisters in finalize.
  `gsd_ldsm_clean()` clears what it frees, as in g-s-d ccfcd889.
- xrandr (`65c7568`): stop() unregisters the object, releases the name and zeroes its id, answers "not running"
  while stopped, and clears the touchscreen name and id.
- screensaver-proxy:
  - `8a08786`: unregisters its objects in finalize; Inhibit/UnInhibit answer with the session manager's error, as in
    g-s-d abdaa8f8;
  - `4613f88`: org.freedesktop.ScreenSaver is released in stop() and taken again in start(). stop() sends Uninhibit,
    asynchronously and without waiting for a reply, for the cookies it holds.
  - In a normal session the plugin never stops, so nothing changes there. light-locker +unity5 never receives the
    name from this: it asks once without queueing.
- power (`f566684`): stop() disconnects from the logind proxy; the connection is made with
  `g_signal_connect_object`.
- idle-monitor (`bc8ecef`): one registry of D-Bus watches. Through the Mutter interface a client removes only the
  watches it added there itself. The Muffin interface (+unity16) behaves as before.
- automount:
  - `2026ea4`: session activity from logind's `Active` on the session proxy. Inactive or unknown clears the queue
    of volumes waiting for an unlock.
  - `0824510`: start-up volumes wait for an active session and are mounted once when it becomes active.
  - `5e14f9a`: the test waits on the cancellable instead of 200 ms.
- Tests in `make check`: new programs `test-screensaver-proxy-dbus`, `test-power-stop`, `test-xrandr-dbus` and
  `test-housekeeping-dbus`, and new cases in `test-automount` and `test-idle-monitor-dbus`.
- `c4d23f4`: changelog. There is no library or ABI change.

## Design and existing fixes

- **Design Challenger:** CHANGES_REQUIRED, CHANGES_REQUIRED, then APPROVE (2026-11-29).
  - Round 1 found:
    - the `on_bus_gotten` use-after-free;
    - a deadlock in the planned Uninhibit test;
    - lost automount behaviour;
    - bisectability breaks;
    - an incomplete touchscreen fix.
  - Round 2 corrected where the bus request may be cancelled.
- **Existing fixes:**
  - no newer unity-settings-daemon carries any of these (resolute and 26.10 sources compared);
  - gnome-settings-daemon has the partial equivalents cited above. Its xrandr and automount plugins were removed
    long ago; the automount code is ours;
  - mutter's own `RemoveWatch` does not check the caller either.
- **Trackers:**
  - Launchpad: nothing for these symptoms;
  - GNOME: #344 (= abdaa8f8), #216-#222 (unchecked `register_object`, open), #951/#950 (housekeeping heap
    corruption from a global introduced after our fork; in our tree the variable is local).

## Checks

- **Build** (`build/`): sbuild in resolute-amd64-20261129T135236Z, Status successful. All test programs pass
  (`# FAIL: 0`). The published +unity16 source built in the same chroot also passes (`build-base-unity16/`).
- **Red tests on base** (`build-redtests-on-base/`, branch `a/UNITY-20261002-006-redtests` on `82e9267`): 13 of the
  15 new cases fail on +unity16 for the stated reason. The other two pass, as designed:
  - `/screensaver-proxy/owned-after-early-stop`, a regression guard;
  - `/automount/prompt/withdrawn-when-provider-appears`, red only statistically.
- **Verifier (code and build):** PASS, 2026-11-29.
- **Target** (`target-dev/`, 2026-11-29): the +unity17 debs from `build/` on the published stack, cold boot.
  - Boot clean, no u-s-d warnings. light-locker owns both ScreenSaver names; the XRANDR and Housekeeping objects
    are present.
  - Locking works through light-locker, by `loginctl lock-session` and by idle (Unity's SetActive/LockRequested/
    Lock).
  - screensaver-proxy off/on: u-s-d leaves the org.freedesktop.ScreenSaver queue and rejoins it, with no warnings.
  - Power plugin off, then suspend and resume (10 s): u-s-d keeps its PID, no crash, no warnings; locked after
    resume.
  - xrandr off/on: the name and object go and come back, with no "Invalid id" warning. ApplyConfiguration is
    answered: with no `~/.config/unity-monitors.xml` yet, u-s-d shows its error dialog and replies once it is closed.
  - housekeeping with a user ignore-paths, off/on twice: no crash; the object is kept.
  - Session `Active` follows a switch away and back.
  - automount: in the active session an inserted disc is mounted. A disc inserted while switched away is not
    mounted, as intended. After the return it is still not mounted: `check_screen_lock_and_mount()` drops volumes
    added while the session is inactive. That code is identical in +unity16 and comes from upstream, so it is
    pre-existing, not a regression; queueing them is the separate candidate UNITY-20261201-001.

TARGET_TODO

## Not changed / known limits

- A volume hot-plugged while the session is inactive is not mounted after the return (pre-existing; see above).
- UNITY-20261017-006 (ActiveChanged on org.freedesktop.ScreenSaver) is not part of this build.
