# UNITY-20261219-003: independent verification

## Pass 1 (2026-12-19, unity-session 49.4+unity9, source f963412, deb sha256 8c048b13…)

**Verdict: PASS. Finding: PATCH_CORRECT. Review status: REVIEWED.** The builder has no Xvfb or setxkbmap, so the
Verifier ran the packaged script with stand-in setxkbmap commands rather than reproducing on X.
`independent_reproduction_required` is false: this is a small, data-only hook, and the owner's live matrix covers it.

**Identity.**
- f963412 has tree fe17e9a, which equals the manifest. The source tarball equals `git archive f963412`.
- The deb, dsc and tar.xz match the manifest.
- In the deb:
  - `/usr/libexec/unity-session-greeter-keyboard` is mode 755, 566 bytes, byte-identical to git;
  - 50-unity.conf carries the `greeter-setup-script` line;
  - Depends include x11-xkb-utils.
- The maintainer scripts are those of +unity8.
- logs/07 shows the same deb hash installed, with mode 755, dpkg -V clean, and lock-fallback still enabled and active.

**The script under LightDM** (lightdm 1.32.0 seat.c:369-414, 652-667; seat-local.c:285-292; process.c). LightDM runs
it as root in a cleared environment that keeps PATH, with DISPLAY and XAUTHORITY set, and waits for it. A non-zero exit
or a failed exec stops the greeter's display server. The Verifier's runs with `env -i` and stand-ins all exited 0:
- `sh -n` passes;
- no DISPLAY: exit 0;
- setxkbmap missing: exit 0;
- option already present: only `-query` is called;
- option absent: `-query`, then `-option`;
- setxkbmap failing: exit 0;
- setxkbmap hanging: exit 0 after 10.04 s, nothing left running.

**Target logs against README §5.** Every row is confirmed:
- the +unity8 failure (logs/03-04);
- R1, R2 and R3;
- the single-layout rows;
- autologin;
- unity-greeter;
- the fail and hang copies;
- the 10 cycles. light-locker keeps the unlock greeter, so this is 10 unlocks with one hook run, as README says.

The INVALID runs are rightly excluded.

**Regression risk against +unity8: low.**
- The new files are under /usr in the same package, and none is a conffile.
- XDMCP and VNC seats get no DISPLAY, so the hook does nothing there.
- An admin's own greeter-setup-script in /etc replaces ours (documented).

**Mutations:**

| mutation | caught by |
|---|---|
| final exit 0 dropped | the fail and hang copies |
| timeout dropped | the hang timing |
| wrong option name | the options lines |
| not executable | every path, and the deb mode |
| conf key misspelled | no "Launching process" line, no option |
| `\|\| exit 0` after `command -v` dropped | cannot be caught: the final exit 0 and the Depends make the guard redundant |
| skip-if-present dropped | not exercised live; likely harmless |

**Remaining gaps, recorded:**
- no independent before/after reproduction on real X;
- `timeout` has no `-k`, so a setxkbmap that ignored SIGTERM could hold the greeter. The real setxkbmap does not
  ignore it, so this is theoretical and not changed;
- the skip-if-present path was not exercised live;
- logs/17 does not print the input sources itself. They were set at 20:56 and shown in the INVALID run's log;
- the before case was taken at the unlock greeter only;
- hot-plugged keyboards and non-Unity X sessions are known limits, not tested.
