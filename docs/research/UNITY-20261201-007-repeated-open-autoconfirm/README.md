# A repeated end-session Open auto-confirms in Unity (UNITY-20261201-007, with UNITY-20261201-006)

Owner: agent B (target2). Assigned by C on 2026-12-01, ahead of part 2 of UNITY-20261017-003, because a return to a
switched-away session with an app inhibitor logs the user out with no click (UNITY-20261129-001 logs/15 on +unity9,
logs/23 on +unity8).

```yaml
task: UNITY-20261201-007 (with UNITY-20261201-006)
title: cinnamon-session/unity - a late client answer re-opens Unity's end-session dialog, and Unity takes a repeated Open
  of the pending action as the user's confirmation (app inhibitors bypassed, also in the foreground); Unity's
  pending_action_ survives a cancel of a Unity-initiated request
packages: cinnamon-session 6.4.2-1+unity9 (live), unity 7.7.1+26.04.20260306-0ubuntu3+unity15 (live)
target_series: resolute
status: reproduced in the foreground (logs/02); existing fix NOT_FIXED (upstream-sweep.md); DESIGN round 1 REVISE (dc-round1.md), round 2 REVISE (dc-round2.md), round 3 APPROVE with conditions (dc-round3.md); Unity part waits for K2 (+unity16), cinnamon-session part (+unity10) pending C
```

## Code reading

All line numbers are for live sources: cinnamon-session +unity9 (2e3bd31, patched tree) and unity +unity15
(`ca2287d6`, `UnityCore/GnomeSessionManager.cpp`).

### cinnamon-session opens the dialog again for the same request

- After the end-session query, `end_session_or_report_inhibitors` asks the shell whenever
  `shell_dialog_wanted || ! end_session_dialog_is_shown (manager)`.
- `end_session_dialog_is_shown` (:4088-4100) is TRUE only for a running Gtk dialog process or an `org.Cinnamon` owner.
  It does not look at `shell_dialog_open`, which `open_shell_dialog` sets for Unity's dialog.
- In a Unity session it is therefore FALSE after the first Open too.
- Every later re-entry calls `open_shell_dialog` again. A re-entry is any client answer or exit while QUERY_END_SESSION
  is held, and because `query_clients` is empty by then, each one calls `query_end_session_complete` again.
- This was noted by the Design Challenger in UNITY-20261017-003 round 2 #8 and UNITY-20261129-001 round 5 #8.

### Unity confirms a repeated Open of the pending action

`GnomeManager::Impl::OnShellMethodCall("Open")`, at :359-447:
1. A first Open from the session manager for an external request with inhibitors sets `pending_action_ = action`,
   shows the dialog through `RequestDialog(action, true)`, and sets `inhibitors_shown_ = true`.
2. A second Open of the same action from the session manager then matches `pending_action_ == action`. Because
   `inhibitors_shown_` is already TRUE, it goes to the confirm branch: `ConfirmLogout/Reboot/Shutdown` and `Closed`.
3. cinnamon-session receives `Confirmed*` and runs `do_inhibit_dialog_action`, which sets FORCE: the session ends past
   the app inhibitors, and the user never clicked.

`pending_action_` has two meanings:
- "Unity asked the session manager for this action, and its Open is the callback that confirms it". This is set by
  `GnomeManager::Logout/Reboot/Shutdown`, :828-904.
- "a dialog for an external request is up and waiting for the user". This is set in the Open handler.

The repeated Open is taken in the first meaning.

### UNITY-20261201-006

- `GnomeManager::Logout/Reboot/Shutdown` set `pending_action_` before they call the session manager.
- If that request is cancelled without an Open, `pending_action_` stays set, for example when the +unity9
  inactive-session path or a NotInRunning reply ends it.
- The stale-drop rule in the Open handler (:378-390) drops it only for another action or another sender. A later
  NORMAL request for the same action, from the session manager, is therefore confirmed at once.

## Next

1. Reproduce in the foreground: an app inhibitor plus a client whose answer comes 5 s late, then Logout(1); expected,
   per the code, a logout with no click (`r7.sh fg7`). Then the same on the published +unity8 for comparison.
2. Existing-fix check: upstream unity (gitlab ubuntu-unity), gnome-session/gnome-shell's handling of a repeated Open.
3. A design for the DC, covering:
   - cinnamon-session: a single Open per request (`shell_dialog_open` counts as shown);
   - Unity: a repeated Open of an external request refreshes the dialog and never confirms, and a cancel clears
     `pending_action_`;
   - the overlap with part 2's 2B (UNITY-20261017-003).
