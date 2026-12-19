# UNITY-20261219-003 Design Challenger, patch review round 1 (2026-12-19)

Reviewed: unity-session b/UNITY-20261219-003, da7bdc2 and f963412 on +unity8 0df1b02, and the run-1 sbuild log.

**APPROVE.** The patch needs no change. The notes below are for the target run and the record.

1. **The script meets the round-1 conditions.**
   - It never blocks for more than about 10 s: two calls, each under `timeout 5`.
   - It always exits 0, and skips when the option is already present. It only calls setxkbmap.
   - The `grp:win_space_toggle` substring match is safe, because no other option name contains it.
   - Without a local X server, DISPLAY is unset and setxkbmap fails at once, with exit 0.
2. **Environment.** LightDM's cleared environment keeps its own PATH, or a fallback that contains /usr/bin
   (seat.c:376-389). The script runs as root with DISPLAY and XAUTHORITY set, and LightDM waits for it
   (process.c:282-287). A non-zero exit or a death by signal fails the greeter; the script avoids both.
3. **xkb.** `-option X` keeps the layouts and options from _XKB_RULES_NAMES, which include 00-keyboard.conf's
   Alt+Shift. To confirm on the target.
4. **Configuration.** `greeter-setup-script` under `[Seat:*]` in /usr/share/lightdm/lightdm.conf.d/50-unity.conf is
   read at seat.c:660. An admin's own key replaces it. It applies to every greeter, unity-greeter included.
5. **Packaging.**
   - The source is 3.0 (native), so the mode is kept; the built deb has `-rwxr-xr-x ./usr/libexec/...` (log:701).
   - x11-xkb-utils is in Depends (log:650).
   - The changelog states the single-layout change and the two keys.
6. **The +unity8 postrm.** No conflict: on upgrade, `lacks_unit` is false for +unity9.
7. **Record.** DESIGN revision 2 named another path; the patch uses /usr/libexec/unity-session-greeter-keyboard in
   50-unity.conf. Fixed in DESIGN.md.
8. **Additions to the test matrix:**
   - (a) reboot, or restart lightdm, after installing, because LightDM reads its configuration only at start;
   - (b) test the upgrade from +unity8 to +unity9, and that unity-session-lock-fallback.service stays enabled;
   - (c) run the fail and hang copies through an /etc/lightdm/lightdm.conf.d override, not by editing the packaged
     file;
   - (d) for unity-greeter, check that it behaves the same, since the hook runs there too, and that its per-user layout
     selection keeps the option;
   - (e) record `setxkbmap -query` on the greeter display in both keyboard states;
   - (f) measure the time the hook adds per greeter from lightdm.log ("Launching process" to "Exit status").
