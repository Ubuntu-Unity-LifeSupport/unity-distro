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
