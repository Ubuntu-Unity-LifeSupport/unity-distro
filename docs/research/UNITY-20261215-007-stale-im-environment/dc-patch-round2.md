# UNITY-20261215-007 Design Challenger, patch review round 2 (2026-12-19)

Reviewed: unity-session 0df1b02..dc69bf7 (run-systemd-session), the systemd 259.5 sources (environment-d-generator.c,
escape.c shell_maybe_quote), README §5, logs/31-34 and dc-patch-round1.md with the owner's follow-up. The unquoting line
was run in dash.

**APPROVE.**

1. **The subshell import is correct.**
   - It imports everything but the five login-session variables; logs/32 and 34 show DISPLAY and XAUTHORITY in the
     manager.
   - The unset affects only the subshell.
   - set -e has no effect inside the `||` list. This matches 95dbus.
2. **The unquoting is correct and safe.**
   - Without flags, shell_maybe_quote returns either the plain value or a double-quoted string in which `"`, `\`, `` ` ``
     and `$` are escaped. Control characters become C escapes, so each variable is exactly one line, and eval only
     assigns a literal.
   - No input was found that runs code. The eval runs inside `$( )`.
   - dash results:
     - `xim`: as is;
     - `"wayland;fcitx;ibus"`: unquoted;
     - a value with quotes, `$HOME`, backticks and backslashes: literal;
     - `V=`: empty, so unset;
     - an unterminated quote: `|| d=`, and the script continues.
   - grep with no match: the pipeline returns tail's status (0), and dash has no pipefail.
   - Cosmetic: `~` is not quoted by systemd, so it would be tilde-expanded; real IM values never contain it.
3. **Round 1:**
   - items 1, 2, 5 and 6 are closed;
   - not blocking: the harness has no quoted-generator case. The generator's absolute path cannot be stubbed there.
     logs/33 covers the quoted case with the real generator.
4. **README §5 is supported.**
   - The stock file leaves no XDG variables in a new manager (logs/31). P3 on the same manager shows none either
     (logs/32-34).
   - The quoted value reaches compiz unquoted; the `$'...'` is systemctl's display format.
   - The restore is recorded.
   - Minor: the "Code" paragraph is to name dc69bf7.

The remaining step: a short repeat with the real package (Q1, envd, E4 once, autologin), then the Verifier.
