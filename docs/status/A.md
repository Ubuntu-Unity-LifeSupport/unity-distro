# Agent A - running state

Test desktop: `target` (192.168.56.20, VM `target-desktop`, snapshot `Clean-updated-2026-09-23`)
Build directory: `~/work/a`

## Now (2026-12-12)

**UNITY-20261017-001 DONE** (one launcher for autostart entries): three publications live and merged -
unity-settings-daemon +unity18 (01:50:31Z), cinnamon-session +unity11 (UNITY-20261212-004, 05:39:01Z), unity-session
+unity3 (UNITY-20261212-005, 07:09:35Z); main 3ff8dc0. Residual UNITY-20261212-012; gaps UNITY-20261202-004/-005.
`/srv/build/A-1017-001` removed.

**UNITY-20261212-009** (sanchox's unity-control-center PR #1, Sound panel and PipeWire port changes), REVIEW, on hold
until C starts the gate (May needed at the signer console: first source upload of u-c-c, new dbgsym names).
Worktree `~/work/a/unity-distro-1212-009`, meta branch `a/UNITY-20261212-009` (77f4dd3), package branch
`a/UNITY-20261212-009` at 3d86c16 (his 624fa5d, e6c0a5b unchanged; ours 06687df, 3d86c16). Design Challenger APPROVE,
Verifier PASS (round 2). Build in the card's `build/` (deb/tar.gz git-ignored, kept in the worktree).
Next: merge main; aptly db backup, repo add, snapshot from the then-live base, version safety, peer notice to B; gate as
the last commit; READY_TO_PUBLISH. Not before 2026-12-13 UTC; chroot 20261210 usable until 2026-12-17. Before the
unity/resolute fast-forward tell C (GitHub closes PR #1). Then pause (May, via C).
Private notes: `~/work/a/drafts-1212-009`. Scratch `/srv/build/A-1212-009` (Ubuntu source copy, build script).

## State of `target`

2026-12-12 07:20Z: live stack from the repository: unity-settings-daemon +unity18, cinnamon-session +unity11,
unity-session +unity3, unity +unity17, light-locker +unity6, kernel 7.0.0-48; running. No debug drop-in; test files
removed (capture scripts stay in `~`). `~/.dirty` present. Restored from `Published-stack-2026-10-08` on 2026-12-10.
Earlier states below are history:

2026-10-08 03:15Z: published stack from our repository, including u-s-d
+unity11 (the three debs taken from the repository with apt-get download,
equal to the published ones), with the two dbgsym packages of the tested
build; cinnamon-session 6.4.2-1+unity3; no `gnome.is_vm`; test scripts and
debs in `~`; `~/.dirty` present. vbox MCP unavailable (checks over ssh).
Earlier states below are history:

Restored again 2026-09-29 11:04Z (UNITY-20260927-040) from
`Clean-updated-2026-09-23` (fresh boot, no `~/.dirty`), our repository added,
`full-upgrade`; xdotool, x11-utils, xterm, python3-evdev installed. After the
tests: unity back to the published `+unity11`, workspaces 1x1 again, test
files removed, rebooted; the two 047 capture files stay in `~`. `~/.dirty`
present. The earlier restore of the same day (below) is superseded:

Restored 2026-09-29 07:55Z from `Clean-updated-2026-09-23` (confirmed from
the guest: fresh boot, no `~/.dirty`), then: our aptly added
(`/etc/apt/sources.list.d/unity-distro.list`, key
`/usr/share/keyrings/unity-distro.gpg`), `full-upgrade` to our stack;
xdotool, xauth, x11-utils installed. lightdm back to aptly `+unity1` after
the +unity2 tests; the test user `utest`, the pam_exec test hook and the test
scripts removed. `~/.dirty` present. Everything older in this file's history
(the pre-2026-09-29 target state) no longer applies - the snapshot restore
discarded it.

## Mine in `packages/`

- `packages/unity` - branches `unity/resolute` (released `+unity9`),
  `mr/stale-pending-action` (worktree `/var/tmp/sbuild-claude/unity-mr`),
  `exp/option-b-request-shutdown` (rejected experiment).
- `packages/cinnamon-session` - gbp repository, branch `unity/resolute`
  (`6.4.2-1+unity3`), https://github.com/Ubuntu-Unity-LifeSupport/cinnamon-session.
- `packages/unity` - task branch `a/UNITY-20260927-040` (`+unity12`, not in our repository yet; checkout `~/work/a/040-unity`).
- `packages/unity` branch `wip/confirm-inhibitors` (worktree `~/work/a/unity`),
  `+unity3` (not published) and `+unity4`.
- `packages/compiz` - branch `unity/resolute` (`+unity2`), https://github.com/Ubuntu-Unity-LifeSupport/compiz.
- `packages/unity` - `unity/resolute` at `+unity8` (tag), built from worktree
  `~/work/a/unity` branch `fix/compiz-teardown` (merged).
- `packages/lightdm` - gbp, branch `unity/resolute` (`1.32.0-6ubuntu4+unity1`), https://github.com/Ubuntu-Unity-LifeSupport/lightdm; branch `a/UNITY-20260928-019` (`+unity2`, not published; checkout `~/work/a/019-lightdm`).
- `packages/unity-session` - branch `unity/resolute` (`49.4+unity1`), https://github.com/Ubuntu-Unity-LifeSupport/unity-session.
- (`packages/gtk-nocsd` handed to agent B, 2026-09-26.)
- `packages/unity-settings-daemon` - branch `unity/resolute` (`0ubuntu7+unity4`, worktree `~/work/a/usd`, based on the unreleased git head 216f054), https://github.com/Ubuntu-Unity-LifeSupport/unity-settings-daemon.
- `packages/unity-greeter` - branch `unity/resolute` (`25.04.1-0ubuntu1+unity1`, native), https://github.com/Ubuntu-Unity-LifeSupport/unity-greeter.
- `packages/unity-control-center` - branch `unity/resolute` (`0ubuntu13+unity2`), https://github.com/Ubuntu-Unity-LifeSupport/unity-control-center.
- `packages/session-migration` - branch `unity/resolute` (`0.3.9build2+unity1`), https://github.com/Ubuntu-Unity-LifeSupport/session-migration.
