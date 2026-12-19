# UNITY-20261215-007 Design Challenger, patch review round 1 (2026-12-19)

Reviewed: unity-session b/UNITY-20261215-007 0df1b02..1129d59 (run-systemd-session), README §5 and logs/16-29.

**REVISE.** The reorder in 1129d59 is right, and the shell holds under set -e and dash. Two things had to change before
the build.

1. **The re-import carried the login-session variables.**
   - `dbus-update-activation-environment --systemd --all` ran with run-systemd-session's own environment, which is the
     Xsession's.
   - 95dbus unsets XDG_SEAT, XDG_SEAT_PATH, XDG_SESSION_ID, XDG_SESSION_PATH and XDG_VTNR in a subshell before the same
     call.
   - So the manager and dbus-daemon would get one login session's id, seat and VT, and keep them after logout. That
     breaks what indicator-session +unity2 (UNITY-20261214-003), cinnamon-session's XDG_SESSION_ID lookup and
     unity-settings-daemon's automount rely on.

   Fix: unset them in a subshell before the import, and check the manager on target.
2. **The environment.d generator prints shell-quoted values** (systemd 259.5 environment-d-generator.c:78-81), and the
   quotes were passed on as text. For Qt 6's `QT_IM_MODULES=wayland;fcitx;ibus` they would reach the manager with the
   quotes.

   Fix: unquote the matched line in a subshell; add a quoted case.
3. **Shell** (set -e, dash, fixed names, missing generator): correct.
4. **The environment.d branch:**
   - a value the user removes stays until the next session start, which then corrects it;
   - the session's value still wins over environment.d, as 95dbus does today;
   - acceptable.
5. **"Functionally the same" for empty against unset** is verified for GTK 3, Qt 6 and XIM only; others are expected
   from code reading. Narrow the claim.
6. **The matrix lacked:**
   - the session variables in the manager;
   - a quoted environment.d value.

   Repeat P2-Q1, envd (quoted) and one E4 after the fixes.

## Owner's follow-up

Both fixes are in dc69bf7 (sha256 85e5ecc2...).
- The unquoting was tested in dash with plain, `;`, space and `"`/`$` values (all correct), and against the real
  generator's output on the target (it prints `QT_IM_MODULES="wayland;fcitx;ibus"`).
- **Baseline (logs/31):** with the stock run-systemd-session and a new manager, `show-environment` has none of the five
  XDG variables, so the leak came from r1 and r2 (logs/30 shows XDG_SESSION_ID=10 left in the manager by them).
- **P3 = dc69bf7, placed test-only at 22:15:34Z, restored at 22:18:15Z (dpkg -V clean):**
  - P3-Q1 (logs/32): mode none is clean, gnome-screenshot has the values empty, and there are no XDG variables in the
    manager;
  - P3-envd (logs/33): with `QT_IM_MODULES=wayland;fcitx;ibus` and `GTK_IM_MODULE=xim` in environment.d, compiz has
    both values unquoted;
  - P3-E4 (logs/34): fcitx5 values exactly, no XDG variables, DISPLAY right.
