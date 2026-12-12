# Verifier: cinnamon-session 6.4.2-1+unity10, package fad7453 (2026-12-02)

An independent ephemeral general-purpose subagent, read-only.

VERDICT: INCOMPLETE

The code and the build pass. Test row (c) does not: it says cinnamon-session sent Close, and nothing recorded shows that.

**Findings (blocking first)**

1. **Row (c) claims more than the evidence shows (blocking for PASS).** The claim is at `docs/research/UNITY-20261201-007-repeated-open-autoconfirm/README.md` in the (c) row: "cinnamon-session sent Close; Unity's dialog was hidden". The same claim is in `docs/PATCHES.md:491`: "cancel → Close hides Unity's dialog".
   - `logs/17-cc-cancel-close.txt` has no line showing a Close. The journal grep in `r7.sh:196` looks for "Cancelling|Close" and found nothing. The cancel message is a `g_debug`, which is off, and no `dbus-monitor` was running.
   - `17-cc-after-cancel.png` shows a plain desktop, but that can't tell Close apart from no Close. The test pressed Enter in Unity's dialog before the client cancelled, and Unity hides its dialog itself when the user confirms. No screenshot was taken between the Enter and the cancel.
   - What the evidence does support: the client's cancel puts the session back in RUNNING (`IsSessionRunning true`, `ShutdownCancelled`), and a fresh logout then works with one Enter.
   - To fix, either capture the call (a `dbus-monitor` filter on member `Close` to `org.gnome.Shell` during the cc step), or reword (c) and the PATCHES row to say only what was seen. The patch's main new behaviour (point 5, Close on a cancel the shell did not make) is then untested on target, and that should be listed under "Not covered".

2. **The setup order in the README is wrong (non-blocking).** The README says the setup went Clean-2 → live stack (+unity9, unity +unity15), then `dpkg -i` of +unity10. `logs/10-setup-csm10.txt` shows something else:
   - The first full-upgrade failed with rc=100.
   - `dpkg -i` of +unity10 then went onto the stock packages (cinnamon-session 6.4.2-1 and stock unity).
   - The retry full-upgrade brought in unity +unity15, u-s-d +unity17, light-locker +unity6 and compiz +unity3.
   - cinnamon-session +unity9 was never installed. The stack the tests ran on is still correct, and `dpkg -V` is clean after the retry. The README's reason for the failure, "apt held at boot", is not backed by anything in the log.

**Verified OK**

- **Code, `csm-manager.c` after `quilt push -a` of all 18 patches:**
  - Only the shell's own Canceled path (line 4386) passes `from_shell=TRUE`. The other callers go through `cancel_end_session` with FALSE: the dialog interface (:2861), XSMP/D-Bus client cancels (:3238) and the `launch_gtk_dialog` recovery (:4257).
  - Close is sent asynchronously with no callback (lines 1136-1155). It is skipped when there is no proxy or no owner, so Cinnamon and non-Unity sessions are unaffected. It is sent only after both early returns (phase, terminating).
  - `shell_dialog_wanted` and `shell_dialog_open` are both cleared (lines 1182-1185). A Canceled that Unity +unity15 might send after the Close is ignored, because `shell_dialog_open` is already FALSE (:4377).
  - The new wait-for-the-shell branch (lines 1417-1428) needs NORMAL mode and an open shell dialog. The +unity9 terminate latch sets FORCE and clears `shell_dialog_open` (:3343-3354), so the branch can't fire under terminate. On the fall-through, `end_session_dialog_is_shown` is FALSE in the Unity case, so it reaches `open_shell_dialog`, which sends an empty inhibitor list when nothing inhibits (:4440-4442).
  - No request is left that can never end. If the shell has gone, `open_shell_dialog` fails, clears the flag and falls back to the Gtk dialog. Re-entrancy is safe: the Open is a sync call and Close needs no reply.
  - NO_CONFIRMATION and FORCE behave as before. Reboot and Shutdown leave `logout_mode` at NORMAL, so they wait as designed.
- **Build records:**
  - Source commit fad7453, tree `316b6170…`, matches `git rev-parse`.
  - All 8 artifact SHA-256s and the log's SHA-256 match the files in `build-csm10/`.
  - The `debian.tar.xz` is identical (`diff -r`) to `git archive fad7453 debian`.
  - Chroot 20261129T135236Z, `Status: successful`, `Lintian: pass`.
  - The compiler warnings are the same set as the +unity9 build once line numbers are ignored. The only difference is the `.dsc` name in dpkg-source's unsigned-package warning.
- **Tests:** rows (a) 12-16 and row (b) 11 each match their log, and the screenshots exist. Row (b) honestly reports logout with no click, unchanged. Reboot and -006 are stated as not covered. logs/18 confirms the restore (the `.dirty` marker and `p1/` are gone, packages are stock).
- **Changelog:** 6.4.2-1+unity10 is greater than +unity9 (`dpkg --compare-versions`). The trailer is `Wed, 02 Dec 2026 15:44:18 +0000`, which is UTC.

**Notes**

- The README's "only the three existing warnings" matches the +unity9 baseline. The sbuild log itself has 44 warning lines, so the wording could be clearer.
- The DC round-3 conditions 5 and 6 are about Unity, so they don't apply to this half.
- In 11-fg7, journal lines from the previous test session appear before the step (the "Client7 failed to reply" warning). This does not change the result.
- The scratch copy of the patched tree is at `/tmp/claude-1000/-home-claude/b7902aab-1709-4ec2-8775-3ae2d48a2d1f/scratchpad/verify-u10`.
