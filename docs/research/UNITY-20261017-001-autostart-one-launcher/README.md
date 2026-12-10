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
- unity-settings-daemon +unity18: not built in this chroot yet. An attempt on 2026-12-10 was stopped after 35 failed
  downloads from snapshot.ubuntu.com.

Test plan: [`test-plan.md`](test-plan.md). Publication order: unity-settings-daemon, cinnamon-session, unity-session.
