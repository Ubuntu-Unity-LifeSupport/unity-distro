# UNITY-20261017-001: one launcher for autostart entries in the Unity session

Draft. Test results are added per package as they are measured.

In the Unity session both systemd (`systemd-xdg-autostart-generator`) and cinnamon-session run `/etc/xdg/autostart`.
Twelve entries are launched twice, and entries with `X-GNOME-AutoRestart=true` are not restarted, because the generated
units have a fixed `Restart=no`.

## Change

| Package | Change | Alone |
|---|---|---|
| unity-settings-daemon +unity18 | `X-GNOME-HiddenUnderSystemd=true` in `unity-settings-daemon.desktop`; a test fix (UNITY-20261202-006) | no effect expected |
| cinnamon-session +unity11 | with the key below, launches only `X-systemd-skip=true` entries | no effect expected |
| unity-session +unity3 | sets `X-Unity-AutostartBySystemd=true`; restart drop-ins for four entries; depends on the two above | not installable without them |

Design Challenger: APPROVE (2026-12-02).

## Builds

- unity-session 49.4+unity3 (`d908ae1`): `sbuild` PASS in the 20261210T000000Z chroot, `build-unity-session/`. Lintian did not
  run in that build: 17 downloads for its dependencies failed. It was run separately with the builder's lintian
  2.129.0ubuntu2.1: no errors, one warning, `no-manual-page` for `usr/bin/unity-session`.
- unity-settings-daemon +unity18 (`32358e4`): `sbuild` PASS in the same chroot, `build-usd/`; all `make check` programs
  pass, `test-idle-monitor-dbus` included. Lintian gives the same output as the published +unity17 build (only
  version strings and changelog line numbers differ; the errors are the existing `.la` and native-version ones). The build
  started while the builder's clock was 30.5 h behind after a resume from a saved state; chrony stepped it by +109672 s
  at 2026-12-12 01:20:09Z, so the log shows a jump and the manifest's `build_started` reads 2026-12-10T18:49Z (really
  about 2026-12-12 01:18Z). An earlier attempt on 2026-12-10 was stopped after 35 failed downloads (HTTP 503) from
  snapshot.ubuntu.com.

## unity-settings-daemon +unity18 on target (state S1)

Records in [`target/`](target/), summary in [`gate-usd/target-test.txt`](gate-usd/target-test.txt). cinnamon-session
+unity9, unity-session +unity2 (live). The gated debs installed over +unity17, cold cycle, captured 3 min after boot;
then the downgrade to +unity17 and the same capture for comparison (`S0b-usd17.txt`).

- One unity-settings-daemon, the main process of `unity-settings-daemon.service`, `NRestarts=0`; one light-locker,
  started by cinnamon-session; no app unit restarted; the same session clients as with +unity17 apart from the AT-SPI ones (below).
- Inventory: the same launcher for every entry as with +unity17. Two entries differ between the +unity17 boots (S0 of 2026-12-10 and S0b):
  which launcher starts the AT-SPI bus first (and so which AT-SPI clients register), and which of the two copies of zeitgeist-datahub survives. Both come
  from the double launch this task removes. S1 matches S0 in both. The pulseaudio unit also varies between boots
  (failed in S0, inactive in S0b and S1); it is launched by systemd in every state.
- The autostart file is a conffile: a user who edited `/etc/xdg/autostart/unity-settings-daemon.desktop` is asked by
  dpkg, and keeping the old file only keeps today's behaviour.

Verifier (2026-12-12): **PASS**, REVIEWED (diff, debs against the published +unity17, build logs, raw logs of
UNITY-20261202-006, target records; nothing reproduced by the Verifier). The S0 of 2026-12-10 has no session-client
list, so session clients were compared with S0b only; the extra `at-spi-registryd` client in S1 is attributed to the
AT-SPI bus started by systemd, which no +unity17 boot in these records shows.

Known gap for this publication: UNITY-20261210-001 (the X server IDLETIME race behind UNITY-20261202-006).

Test plan: [`test-plan.md`](test-plan.md). Publication order: unity-settings-daemon, cinnamon-session, unity-session.

## Gate for unity-settings-daemon +unity18 (`gate-usd/`)

- aptly db backup: `/home/claude/backups/UNITY-20261017-001-20261212T014458Z`, list sha256
  `365d444b7a6587d98bbb53a4a34d918ca68a9e475be0621703c4742a232c1ce8`.
- Added to `unity-resolute`: the `.dsc` with its tarball, seven `.deb`/`.ddeb`; every pool file equals the manifest's sha256.
- Snapshot `unity-resolute-20261017-001`; diff against the live `unity-resolute-20261129-003`: only the eight records of
  this build added (`snapshot-diff.txt`).
- Version safety: SAFE (`version-safety.json`); every built binary is apt's candidate at its own version.
- Peer notice: B's ACK (`peer-ack.txt`).

## Published

unity-settings-daemon +unity18 published 2026-12-12 01:50:31Z (snapshot `unity-resolute-20261017-001`). Served debs equal
the build; upgrade from the live repository and a cold boot on target: as S1 (`gate-usd/target-verification.txt`,
`target/S1-live-usd18.txt`). In this boot the AT-SPI bus was started by cinnamon-session, as in S0b with +unity17.

## cinnamon-session +unity11 (UNITY-20261212-004, publication 2 of 3)

publish_aptly.py writes one publish record per task ID, so publications 2 and 3 have their own task IDs
(UNITY-20261212-004, UNITY-20261212-005); design, review and records stay in this card.

Change: `cinnamon-session` `56c1f79` on B's published +unity10 (`fad7453`), one quilt patch,
`Leave-autostart-entries-to-systemd-when-the-session-file-as.patch`:

- `csm-session-fill.c` reads the boolean `X-Unity-AutostartBySystemd` from the session file.
- `is_disabled()` (`csm-autostart-app.c`), only when the key is true: an entry without `X-systemd-skip=true`, or with
  `X-GNOME-HiddenUnderSystemd=true`, is disabled ("left to systemd"); OnlyShowIn/NotShowIn are matched name by name
  against `Unity:Unity7:ubuntu` in order, as GLib does for `XDG_CURRENT_DESKTOP`. The `GNOME` fallback is unchanged.
  The hidden required `unity-settings-daemon.desktop` takes the existing disabled path in `_start_app`.
- Without the key every check is today's code. unity-session +unity3 sets the key.
- The rules are in a new `csm-autostart-skip.c` (GIO only), so they can be tested without the session manager.

Unit test `meson test autostart-skip` (runs in the package build):
- the per-name match equals GLib's own `g_desktop_app_info_get_show_in(info, NULL)` for 121 OnlyShowIn/NotShowIn
  combinations;
- the `X-systemd-skip` / `X-GNOME-HiddenUnderSystemd` rules; skip mode is off until the session file sets it.

The same program with a directory argument prints the decision with and without the key for every `.desktop` file.
Run on builder over target's 47 `/etc/xdg/autostart` entries (u-s-d +unity18 installed;
[`unit-csm-004/`](unit-csm-004/)):
- without the key: 43 entries give the decision cinnamon-session `--debug` logged on 2026-12-02, none differs; four
  have no logged decision that day (nm-applet, notify-osd, orca, DiskUtilityNotify);
- with the key: cinnamon-session starts at-spi-dbus-bus, light-locker-unity, orca, spice-vdagent, user-dirs-update-gtk
  and xdg-user-dirs, as in the design; every other entry is left to systemd or not for Unity.

Build: `sbuild` PASS in the 20261210T000000Z chroot with `--task-id UNITY-20261212-004`, `build-csm-004/`; the test
passes (1 Ok, 0 Fail), lintian passes. The first attempt stopped before the build: the `.orig.tar.gz` was missing
from the worktree; `pristine-tar checkout` produced it (sha256 `c2021caa…9d5b`, equal to B's +unity10 build).

### On target (states S0c, S2, S1c, S3)

Records in [`target/`](target/); compared with `norm.sh` (PIDs removed). Every run: cold cycle, capture 3 min after
boot, no drop-in on `unity-session.service`; unity-session +unity2.

| Record | cinnamon-session | u-s-d | unity |
|---|---|---|---|
| `S0c-csm10-usd17.txt` | +unity10 (live) | +unity17 (served pool) | +unity16 |
| `S2-csm11-usd17.txt`, `S2b-csm11-usd17.txt` | +unity11 (this build) | +unity17 | +unity16 |
| `S3-csm11-usd18.txt`, `S3b-csm11-usd18.txt` | +unity11 | +unity18 (live) | +unity16 |
| `S1c-csm10-usd18.txt` | +unity10 | +unity18 | +unity16 |
| `S3c-csm11-usd18-unity17.txt` | +unity11 | +unity18 | +unity17 (live since 05:12:16Z) |

- One unity-settings-daemon in every state, the main process of `unity-settings-daemon.service`, `NRestarts=0`; no
  app unit restarted; the same launcher for every entry.
- S0c against the earlier +unity9 records: only zeitgeist-datahub differs (which copy survives).
- S2 against S0c: the first S2 boot had the AT-SPI bus from systemd (with its two AT-SPI clients), as in the +unity9
  records S0-20261210 and S1-usd18, and no nemo-desktop session client (nemo-desktop ran, started by systemd, but was
  not registered), which no other record shows. The repeated boot S2b equals S0c line for line. Without the key the
  code path is today's, so neither difference comes from +unity11; the missing client was seen once only.
- S3 and S3b against S1-live: zeitgeist-datahub, the order of the session clients, and evolution-alarm-notify: its
  systemd unit `inactive/dead` and the copy started by cinnamon-session running (cinnamon-session logs it as started,
  so both launchers start it and one copy is gone). cinnamon-session's copy survived in S3, S3b, S1c and S3c, systemd's
  in every earlier record and in the observation run. S1c with cinnamon-session +unity10 equals S3b line for line, so
  it is not from +unity11.
- S3c with unity +unity17 against S3b: only zeitgeist-datahub.
- Observation run (not pass/fail; `cinnamon-session --debug` through a drop-in in `~/.config`, removed afterwards and
  checked gone after the next cold boot): `S3-observation-debug.txt`. The decision of cinnamon-session for each of the
  47 entries equals the 2026-12-02 `--debug` inventory with +unity9; no "left to systemd" line (no key).

All these runs have unity-session +unity2, so the key is off: skip mode itself is tested at unit level only. Its effect
on target (one launcher per entry; no "failed to register" or "required" warning for the hidden required
unity-settings-daemon in the `--debug` log) is measured with unity-session +unity3, UNITY-20261212-005.

Verifier (2026-12-12): **PASS**, REVIEWED (patched tree exported and read; the test rebuilt with ASan/UBSan and run;
extra GLib cases compared; the directory run repeated, byte-identical; target records rechecked with `norm.sh`).
Remarks:
- The per-name match differs from GLib only when the desktop list has an empty part (`Unity::ubuntu`) and the entry
  has `OnlyShowIn=;`; Unity's `DesktopName=Unity:Unity7:ubuntu` has none, so it cannot occur.
- The directory mode of the test copies the desktop checks of `is_disabled()`; blacklist, `Hidden`,
  `X-GNOME-Autostart-enabled` and TryExec are not part of it.

### Gate for cinnamon-session +unity11 (`gate-csm-004/`)

- aptly db backup: `/home/claude/backups/UNITY-20261212-004-20261212T053602Z`, list sha256
  `736ed494e4c3221eb00cef4084f25abe73ca1b547f5d4f0bf3f90cbc47ec6c9c`.
- Added to `unity-resolute`: the `.dsc` with its two tarballs, two `.deb` and the `.ddeb`; every pool file equals the
  manifest's sha256.
- Snapshot `unity-resolute-20261212-004`, taken after B's unity +unity17 was live; diff against the live
  `unity-resolute-20261201-006`: only the four records of this build added (`snapshot-diff.txt`).
- Version safety: SAFE (`version-safety.json`); every built binary is apt's candidate at its own version.
- Peer notice: B's ACK (`peer-ack.txt`).

### Published

cinnamon-session +unity11 published 2026-12-12 05:39:01Z (snapshot `unity-resolute-20261212-004`). Served debs equal
the build; downgrade to +unity10, upgrade from the live repository and a cold boot on target: one unity-settings-daemon,
nothing failed or restarted, the same launchers as in S3c apart from the known boot-to-boot differences
(`gate-csm-004/target-verification.txt`, `target/S3-live-csm11.txt`).

## unity-session +unity3 (UNITY-20261212-005, publication 3 of 3)

Change: `unity-session` `d908ae1` on branch `a/UNITY-20261212-005` (on `unity/resolute` `e137fb1`):
- `unity.session`: `X-Unity-AutostartBySystemd=true`, which turns on the skip mode of cinnamon-session +unity11;
- restart drop-ins `50-unity-restart.conf` (`Restart=on-failure`, `RestartSec=1s`) for the generated units of
  a11y-profile-manager-indicator-autostart, nemo-unity-autostart, onboard-autostart and unity-indicator-appearance;
- `Depends: cinnamon-session (>= 6.4.2-1+unity11)`, `unity-settings-daemon (>= 15.04.1+21.10.20220802-0ubuntu7+unity18)`;
  `Breaks: light-locker (<< 1.8.0-3ubuntu4+unity6)`.

Build: rebuilt with `--task-id UNITY-20261212-005` (`build-us-005/`); the source package and the deb equal the
2026-12-10 build by sha256 (deb `eaf186ba…c8e9`); lintian ran inside sbuild this time: one warning, `no-manual-page`.

### On target (states S4, S5, S6), all with the gated deb

Records in [`target/`](target/) (`S4*`, `S5*`, `S6*`, `S3d*`) and [`target/us3/`](target/us3/). Base: cinnamon-session
+unity11 and unity-settings-daemon +unity18 (live), unity +unity17 (live), light-locker +unity6.

- Upgrade in a running session (S3 to S4 with apt, before any reboot): PIDs of unity-settings-daemon,
  cinnamon-session, light-locker and the four units unchanged; the set of app units unchanged
  (`us3/running-upgrade-*`).
- S4 (`S4-us3.txt`, `S4b-us3.txt`, `S4c`, `S4f`; cold boots): one unity-settings-daemon, the main process of its service,
  `NRestarts=0`; one light-locker, child of cinnamon-session; print-applet not running; no app unit restarted. Between
  boots the known differences remain (AT-SPI bus owner, zeitgeist-datahub's unit, pulseaudio's unit).
- Observation run (`S4-observation-debug.txt`, `cinnamon-session --debug` through a drop-in, removed and checked gone
  after the next boot): cinnamon-session starts exactly at-spi-dbus-bus, light-locker-unity, spice-vdagent,
  user-dirs-update-gtk and xdg-user-dirs (orca's condition is false); 18 entries are "left to systemd"; the rest are
  not for Unity. No "required" or "failed to register" warning; the hidden required `unity-settings-daemon.desktop`
  is not started by cinnamon-session and the session is accepted.
- Session clients: compared with the states without the key, one client is gone: a client without an app id and
  with pid 0. It is pulseaudio's `module-x11-xsmp` (its ICE peer on cinnamon-session's socket, `us3/clients-us2.txt`),
  loaded by the copy of `start-pulseaudio-x11` that cinnamon-session runs today. `pulseaudio.desktop` has
  `X-GNOME-HiddenUnderSystemd=true` and no `X-systemd-skip`, so in skip mode neither launcher runs it; systemd's
  `pulseaudio-x11.service` loads `module-x11-publish` and `module-x11-cork-request` once (today they are loaded twice)
  and no `module-x11-xsmp` (`us3/pulseaudio-x11-S4.txt`), as in a GNOME session under systemd.
- Lock and unlock once with light-locker (`us3/lock-unlock.txt`): light-locker's lock screen; unlocked through logind.
- Restart drop-ins (`us3/restart-test.txt`, `us3/crash-loop.txt`): `systemctl --user cat` shows
  `50-unity-restart.conf` for all four; SIGKILL to the main PID: new PID, `NRestarts=1` for each; SIGTERM, a clean
  signal for `Restart=on-failure`: not restarted, for each; crash loop on unity-indicator-appearance, SIGKILL to every
  new PID: after the 5th restart the unit is `failed` ("Start request repeated too quickly", `StartLimitBurst=5` in
  10 s); the session goes on. At login all four have `NRestarts=0`.
- Package relations (`us3/package-relations.txt`, `apt-get -s`): unity-session +unity3 with cinnamon-session +unity10,
  with unity-settings-daemon +unity17, and with light-locker +unity5: each refused.
- light-locker absent (`us3/ll-absent.txt`, removed, not purged): no locker process, compiz owns
  `org.gnome.ScreenSaver`, no error dialog; cinnamon-session logs that it cannot read the two light-locker autostart
  files (their binary is gone), as without this change; `loginctl lock-session` shows Unity's own lock screen,
  unlocked. light-locker reinstalled.
- Session end (`us3/session-end-*`):
  - Logout from the Unity dialog: the greeter comes back; no app unit active afterwards, only the user manager's
    services (kept by the ssh session). A new login without a reboot (LightDM restarted, autologin): one copy of every
    autostart program (`S4d-us3-after-logout-relogin.txt`).
  - Logout with an inhibitor (`Inhibit` flag 1 held by a test process): the dialog shows the inhibitor warning; after
    the confirmation the session ends.
  - Shutdown from the full dialog (Shut Down focused, Enter): the machine powered off in 7 s, the journal ends with a
    normal shutdown; the next boot is S4 (`S4e-us3-after-dialog-shutdown.txt`).
  - Restart: the dialog offers it and focuses it (Left from Shut Down); it was cancelled with Escape and the session went
    on. It was not run to the end: our target rule forbids a reboot from inside the guest (the Guru Meditations on
    target2 came from in-guest reboots), and +unity3 and +unity11 do not touch the end-session code, where restart and
    shutdown differ only in the final logind call. The restart path through the dialog was run by B on cinnamon-session
    +unity10 with unity +unity17 (UNITY-20261201-007 card: T11, Restart with an app inhibitor, the dialog came back, no
    reboot; and T10's first try, where a dialog Restart rebooted target2 cleanly).
- Downgrade to unity-session +unity2 from S4, cold cycle (`S3d-us2-downgraded-from-S4.txt`): as the live S3 again (two
  launchers; the pulseaudio client is back), apart from the known boot-to-boot differences.
- Forced, for information only:
  - S5, cinnamon-session +unity10 with unity-session +unity3 (`S5-forced-csm10-us3.txt`): cinnamon-session ignores the
    key and launches as today; the restart drop-ins are active.
  - S6, unity-settings-daemon +unity17 with unity-session +unity3 (`S6-forced-usd17-us3.txt`, `us3/S6-notes.txt`): the
    entry has no `X-GNOME-HiddenUnderSystemd`, so cinnamon-session starts unity-settings-daemon itself; the service's
    copy starts too and exits ("Name taken or bus went away"), leaving the service inactive. This is what the
    versioned Depends prevents.
- Afterwards the target was restored to S4 (`S4f-us3-restored.txt`).
