# UNITY-20261002-006: unity-settings-daemon +unity17 (plugin stop/start, D-Bus registrations, automount gating)

Agent A, target `target-desktop`. Published 2026-12-01 17:49:52Z (snapshot unity-resolute-20261002-006); target
verification from the live repository PASS (`gate/target-verification.txt`). One build carrying nine board tasks:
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
| unity-settings-daemon | 15.04.1+21.10.20220802-0ubuntu7+unity17 | 18 commits on the published +unity16, `82e9267..0a4a8ce`, branch `a/UNITY-20261002-006`. |

- `on_bus_gotten` calls `g_bus_get_finish` first and returns on cancel, without touching the manager. This follows
  gnome-settings-daemon 97a95f00.
  - screensaver-proxy and housekeeping cancel their bus request only in finalize;
  - xrandr cancels it in stop(), as before.
- housekeeping (`8088a72`) keeps its D-Bus registration across stop() and unregisters in finalize.
  `gsd_ldsm_clean()` makes a stop and start of the disk space check safe, with three separate effects:
  - The settings handler. It clears what it frees, as in g-s-d ccfcd889, and first disconnects
    `gsd_ldsm_update_config()`: the plugin's own `active` key is in the same schema, so the change that stops the
    plugin still reached that handler after the clean-up.
  - The `mounts-changed` handler on the shared mount monitor (pre-existing). The monitor is the process-wide
    GUnixMountMonitor, which other plugins keep alive, so the handler stayed connected after stop(). A mount change
    while the plugin was stopped re-armed the periodic check, and the next start returned early ("already
    initialized"), leaving the disk space check off until the daemon restarted.
  - The notification reference. `on_notification_closed()` drops the reference of the notification that closed and
    clears the global only if it is still that notification, because a stop forgets a low disk space notification
    whose "closed" signal arrives later.
  - A dialog open during a stop is a separate, pre-existing case: UNITY-20261201-002.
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
- `0a4a8ce`: changelog. There is no library or ABI change.

## Design and existing fixes

- **Design Challenger:** CHANGES_REQUIRED, CHANGES_REQUIRED, then APPROVE (2026-11-29).
  - Round 1 found:
    - the `on_bus_gotten` use-after-free;
    - a deadlock in the planned Uninhibit test;
    - lost automount behaviour;
    - bisectability breaks;
    - an incomplete touchscreen fix.
  - Round 2 corrected where the bus request may be cancelled.
  - A delta round after the target run approved the three housekeeping changes above (2026-12-01).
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

- **Build** (`build/`, source `0a4a8ce`): sbuild in resolute-amd64-20261129T135236Z, Status successful. All test
  programs pass (`# FAIL: 0`). The published +unity16 source built in the same chroot also passes
  (`build-base-unity16/`).
  - The first build, `c4d23f4` (`build-series1-superseded/`), differs only in the housekeeping change and its changelog
    text. It was never published; its packages were removed from the local repository and its snapshot dropped
    (`gate/stale-unity17-removal.txt`).
- **Red tests on base** (`build-redtests-on-base/`, branch `a/UNITY-20261002-006-redtests` on `82e9267`): 13 of the
  15 new cases fail on +unity16 for the stated reason. The other two pass, as designed:
  - `/screensaver-proxy/owned-after-early-stop`, a regression guard;
  - `/automount/prompt/withdrawn-when-provider-appears`, red only statistically.
- **Verifier:** the code and build stage PASS (2026-11-29). The final round (2026-12-01) found the housekeeping
  assertion lines in run 1 and asked for exact wording. Both are fixed here; the final verdict is in the release
  record.
- **Target** (`gate/target-test.txt`; raw files in `target-dev/` and `target-series2/`):
  - **Run 1 (first build):**
    - boot clean;
    - locking through light-locker, by `loginctl` and by idle;
    - screensaver-proxy leaves and rejoins the org.freedesktop.ScreenSaver queue;
    - power plugin off, then suspend and resume: no crash;
    - xrandr off/on with no "Invalid id" warning;
    - housekeeping off/on: no crash, but GLib assertion lines after each stop;
    - a disc inserted while switched away is not mounted after the return.
  - **Run 2:**
    - the disc check on the published +unity16 gives the same result: pre-existing, candidate UNITY-20261201-001;
    - Unity Control Center Displays Apply works after an xrandr off/on, including Apply with a saved configuration.
      A direct ApplyConfiguration call with no saved configuration only showed u-s-d's error dialog; its reply was
      not observed.
  - **Run 3:**
    - On +unity16, 16 GLib assertion lines after every housekeeping stop. +unity16 also reads its stale settings
      pointer, so the problem is pre-existing; the first build only made more of it visible.
    - On the gated build, 0 assertion lines over a boot with 10 off/on cycles, a stop, a disc mounted while stopped
      and the next start; no "already initialized".
    - Locking, screensaver-proxy and xrandr checked again on the gated build.
    - A low disk space notification could not be produced in the VM (tried on the +unity16 boot), so that change
      rests on review.

## Not changed / known limits

- A volume hot-plugged while the session is inactive is not mounted after the return (pre-existing; see above).
- A housekeeping dialog open during a stop (UNITY-20261201-002).
- UNITY-20261017-006 (ActiveChanged on org.freedesktop.ScreenSaver) is not part of this build.
