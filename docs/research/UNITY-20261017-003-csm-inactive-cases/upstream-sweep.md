# Existing-fix sweep (UNITY-20261017-003, 2026-11-29)

A subagent ran a bounded sweep of about 10 minutes. The owner checked its statements on the code paths against our patched 6.4.2-1+unity8 tree.

## Question

Has anyone upstream handled "end-session inhibitors / not-responding clients while the session is inactive"?

## Versions (rmadison)

| package | versions |
|---|---|
| cinnamon-session | resolute 6.4.2-1; stonking 6.6.4-1; tenacious 6.6.4-2 |
| cinnamon-session upstream | tags 6.6.4, 6.7.6-unstable, 6.8.0 (2026-10-27); master 7bedb01 |
| gnome-session | resolute-updates 50.1-0ubuntu0.1; stonking and tenacious 51.0-0ubuntu1 |
| gnome-session upstream | main c03b9188 (2026-11-28) |

## linuxmint/cinnamon-session master: NOT_FIXED

`csm-manager.c` never reads the session's active state.

The code paths are unchanged:
- `end_session_or_report_inhibitors()` sends the request to the dialog whenever logout is inhibited.
- `_on_query_end_session_timeout()` skips "Not responding" only for a FORCE logout.
- `request_reboot()` and `request_shutdown()` set only `logout_type`.

Nearby commits that do not address this:
- `9409c18` (#215): PrepareForShutdown.
- `2f256e0` (#219, 6.8.0): block-weak, which covers the opposite case, an inactive session that blocks the active one's reboot.
- `b2736df`: tracks the dialog process.

There are no issues about inactive or switched-away sessions. #216 (open) is a reboot hang in an active session.

## GNOME gnome-session main: NOT_FIXED (same design)

The active state is only exported over D-Bus (gsm-manager.c:2123).
- Reboot and shutdown set only `logout_type`.
- `_on_query_end_session_timeout` treats only FORCE specially.
- A JIT inhibitor is created when `!is_ok`.
- `end_session_or_show_shell_dialog` has no fallback when the shell is not running.

`df8cf27b` (51.0, gnome-session#196, rhbz#2501857) downgrades the logind inhibitor to block-weak. Its message calls this a stop-gap. The stated direction is that the dialog enforces blocking inhibitors and gnome-session explicitly ignores all session inhibitors, leaving the decision to logind/polkit. Those patches are unreleased.

## Debian/Ubuntu trackers: UNKNOWN

Nothing matching was found. Near misses: LP#1887312, LP#2063383, Debian #996668. bugs.debian.org and the GNOME GitLab issue list could not be searched directly (HTTP 406).

## Outcome

NOT_FIXED in both upstreams. Neither has a rule of its own for an end-session request in an inactive session. The trackers are UNKNOWN; the search found no report.
