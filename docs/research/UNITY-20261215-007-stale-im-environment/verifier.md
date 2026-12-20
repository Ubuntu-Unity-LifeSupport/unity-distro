# UNITY-20261215-007: independent verification

## Pass 1 (2026-12-20, unity-session 49.4+unity10, source 06263f3, deb sha256 739bb222…)

**Verdict: PASS. Finding: PATCH_CORRECT. Review status: REVIEWED.** The Verifier operated no VM, so this is not an
independent reproduction. It ran the file at 06263f3 under /bin/sh with stub commands and the real systemd
environment.d generator, in a scratch directory on the builder that was removed afterwards.

**Original failure and root cause.**
- README §2 (logs/04, 05, 13, 14) shows the failure on the unmodified stack: E3, E4, R2, Q0 and Q1. E2 (logs/03), with
  a new user manager, is the clean control.
- Both parts of the cause are shown:
  - 95dbus's `--all` import only sets values (logs/06);
  - cinnamon-session's environment export at exit lands 0.73 s after the new session's import (logs/09, 10).
- The problem only occurs when the user manager outlives the logout (README §3.3).
- The fix is at the right layer. run-systemd-session is the Xsession's client, so its environment is the Xsession's.
  The block runs after the stop of leftover units (`run-systemd-session:12-17`), which is what triggers the late
  export, and before the target starts (`:82`). Upstream has no X11 fix (README §4).

**Patched result.**
- README §5 (the file placed before the build) and §6 (the built package) cover Q1, envd, E4, R2, ibus, autologin
  and the second display. P2-E4 ran 5 of 5 (logs/23).
- logs/42, 44, 46, 47 and 48 were checked. Each shows the expected input-method set in the manager, compiz and a
  D-Bus-activated gnome-screenshot, `manager XDG_*:` empty, DISPLAY equal to the session's, and the installed file as
  85e5ecc2….

**Counterexamples, from the Verifier's own stub runs.**
- **~/.profile or ~/.xsessionrc values.** They are in `printenv`, so the block skips them (line 62) and the `--all`
  re-import keeps them (line 57). Unchanged from stock.
- **Set-but-empty values** count as absent (line 62). They get the environment.d value, or are emptied in dbus-daemon
  and unset in the manager. GTK 3, Qt 6 and XIM type correctly with empty or absent values (logs/17, 19, 24).
- **environment.d quoting.** The real generator shell-quotes `"@im=a b"`, `"it's"` and `"\$(touch …)"`. The block
  passed `XMODIFIERS=@im=a b`, `SDL_IM_MODULE=it's`, a literal `$(…)` and literal backticks through unchanged, and no
  command ran (the marker file was never created). The `eval` at line 69 runs inside `$( )`.
- **The five XDG variables.** They are absent from the `--all` call (lines 55-58) and still present for the later
  calls, so the unset stays inside the subshell. On target: logs/31 (baseline) and logs/42-48.
- **`set -e`** (line 2). With every new call to dbus-update-activation-environment and systemctl failing, and the
  generator path missing, the script returned 0 and `start --wait` still ran. The pipeline at line 66 returns tail's
  status. The first `dbus-update-activation-environment` call (line 5) has no `|| true`; this is pre-existing and
  recorded in README §5.
- **Recorded limitations:**
  - dbus-daemon's forward of an empty value can reach the manager after the unset, which leaves an empty value
    instead of none; this is functionally the same (README §5);
  - a value removed from environment.d stays until the next session start (dc-patch-round1 item 4).
- **Not covered:** `INPUT_METHOD` is not in the block's list (line 61). A value set earlier is cleared only when the
  session sets it again. Not checked: whether im-config 0.62 exports it.

**The compiz XSMP exit (logs/43): outside the change, not blocking.**
- In the failing boot, logs/42's first envq (boot 01:29:39) shows exactly the ibus values, no XDG_*, and DISPLAY=:0.
- On a first boot the manager is new. The re-import repeats what 95dbus imported moments before. The only additions
  are QT_IM_MODULES, SDL_IM_MODULE and GLFW_IM_MODULE, emptied in dbus-daemon and unset in the manager. None of them
  is SESSION_MANAGER, ICEAUTHORITY or another ICE-related variable.
- If the Xsession environment carried SESSION_MANAGER, the re-import would set it again. LightDM does not set it, but
  no log records the Xsession's SESSION_MANAGER, so this is an inference. A stale address would make the connection
  fail; it would not produce a protocol error from a live server. compiz received BadLength from the only session
  manager (pid 2505, logs/43), and the manager pointed to that one.
- The block adds about 35 ms before `start --wait` (logs/28). It does not change the order of unity7.service and
  unity-session.service.
- No path in the diff plausibly produces an ICE BadLength error. Because the +unity9 control is 0 of 1, a rare race
  that exists independently of this change is not ruled out. Backlog UNITY-20261220-001, with an ICE capture if it
  recurs, is adequate.

**Test results.**
- The package has no test suite (`debian/rules` is `dh $@`).
- The stub harness (logs/16-harness-r3) prints rc 0 for each of its 6 cases: 6 run, 0 failed. It has no summary line.
- The runtime evidence is direct state observation, each row tied to a log.
- The excluded runs are rightly excluded:
  - logs/17-empty-values-INVALID-screen-locked: the screen was locked, so nothing was typed; the valid repeat is
    logs/17-empty-values;
  - logs/20 (P1, the ordering defect) is superseded by 1129d59.

**Scope and identity.**
- `f963412..06263f3` changes only run-systemd-session (+35 lines) and debian/changelog (+15 lines).
- The run-systemd-session diff of `f963412..55cf0ad` is byte-identical to the reviewed `0df1b02..dc69bf7`
  (diff sha256 a9ba2f67… both).
- The manifest's source_commit and tree (ffd21509…) match git, and all 6 artifact and log hashes match.
- The tarball equals `git archive 06263f3`.
- In the deb, `usr/libexec/run-systemd-session` has sha256 85e5ecc2…, mode 755, and equals git.
- Against the published +unity9 deb:
  - the file list is identical;
  - the maintainer scripts are unchanged;
  - control differs only in Version and Installed-Size (88 → 90);
  - md5sums differ only for run-systemd-session and changelog.gz.
- Version ordering: 49.4+unity10 > 49.4+unity9 > 49.4.
- sbuild status: successful. Lintian shows three warnings (two in postrm, a missing manual page), none of them in the
  changed file.

**Record notes (not blocking), handled by the owner:**
- the evidence `invariant` now names the environment.d precedence;
- `design_review_record` now names DESIGN.md rev 2 and the APPROVE rounds;
- `INPUT_METHOD` has been added to the card's limitations.
