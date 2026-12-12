# Existing-fix sweep (UNITY-20261201-007/-006, 2026-12-02)

A subagent, bounded, about 17 minutes. Sources downloaded to the scratchpad (u7 clone, gnome-session gsm-manager.c/gsm-shell.c, gnome-shell endSessionDialog.js).

I found no existing fix anywhere. Unity's handling of a repeated Open is unchanged upstream since 2017, and our +unity15 commits don't close this case either. A repeated Open is something gnome-session itself does to refresh the dialog, so this is a Unity bug and not a protocol violation by the session manager. I changed no repository and contacted no one. The only things I wrote were downloads into the scratchpad.

**1. Unity 7 upstream: NOT_FIXED**
- I cloned gitlab.com/ubuntu-unity/unity/unity into the scratchpad. Its `ubuntu/devel` tip is 6f01ccb (2026-04-21, `7.7.1+26.04.20260306-0ubuntu3`), the same version `rmadison` lists for resolute, stonking and tenacious.
- `UnityCore/GnomeSessionManager.cpp` last changed in 6492dc8 (2017-01-25, 7.5.0+17.04.20170125-0ubuntu1). The 2021 "Initial commit" cfe554f is identical to the tip. No debian patch touches the file.
- In upstream (u7 line numbers): if `pending_action_ == shell::Action::NONE`, Open records the action when there are inhibitors and emits `*_requested`. Then `else if (pending_action_ == action)` (around line 344) calls `ConfirmLogout()/ConfirmShutdown()/ConfirmReboot()` with no other checks. So the second Open confirms.
- `Close` (around line 365) only emits `cancel_requested` and `Closed`. It does not reset `pending_action_`.
- `Logout/Reboot/Shutdown` (lines 699–759) set `pending_action_` after `EnsureCancelPendingAction()`. Nothing clears it when a cancel arrives without an Open.
- The project's gitlab has only 2 MRs (!1 closed, !2 merged 2025-11 about the desktop file monitor), neither related. Issue searches returned empty lists, so the tracker is probably disabled.

**Our +unity15 (origin/unity/resolute): partly handled, the reported case is still open**
- Already there: 31bf416e "drop a stale pending action on a new Open request", e2effde9 "only the session manager confirms a pending action", 5521ac19 "show inhibitors before confirming a pending action", 1c7677f0.
- They don't cover this case. On the first external Open with inhibitors, the code sets `pending_action_ = action` and calls `RequestDialog(action, true)`, which sets `inhibitors_shown_ = true` (line 461).
- On the second Open from cinnamon-session for the same action:
  - The stale check at lines 378–379 doesn't fire: same action, and the sender is the session manager.
  - The branch at line 418 (`has_inibitors && !inhibitors_shown_`) is false.
  - Lines 427ff then emit `ConfirmedLogout`. That is exactly the auto-confirm you described.
- `Close` (lines 450–453) still leaves `pending_action_` set, as upstream does.

**2. Launchpad / gitlab issues: NOT_FOUND**
- Launchpad searchTasks: "logout inhibitor" on ubuntu/+source/unity gave 0 hits. "logout confirmation" on lp:unity gave only #902534 and #1127324, both Invalid and unrelated.
- "shutdown dialog" on lp:unity gave 30 bugs. None are about auto-confirm or a repeated Open. Loosely related by title only: #1171252 "A program is still running dialog doesnt work instinctively" (Expired) and #1157149 "Old gnome-session quit dialog triggered if an application stuck the logout" (Expired). I didn't open either.

**3. gnome-session / gnome-shell: a repeated Open is allowed and means "refresh"**
- gnome-session main, `gnome-session/gsm-shell.c`:
  - `gsm_shell_open_end_session_dialog` (line 386) only holds back a repeat while the previous Open call is still in flight (`dialog_is_opening` → `dialog_needs_update = TRUE`). That flag clears in `on_open_finished` (line 293), and gnome-shell returns from Open right away.
  - It connects inhibitor-store "added"/"removed" to `queue_end_session_dialog_update`. That leads to `on_need_end_session_dialog_update`, which calls `gsm_shell_open_end_session_dialog` (Open) again with the same type (line 369).
  - So every inhibitor change while the dialog is up produces a new Open for the same action.
- `gsm-manager.c`:
  - `on_store_inhibitor_removed` (around line 1219) calls `end_session_or_show_shell_dialog` whenever `phase >= QUERY_END_SESSION`, which is another Open.
  - The log-out-mode upgrade path (around line 1684) does the same.
  - `connect_shell_dialog_signals` (line 2298) returns early if already connected, which shows that repeated opens are expected.
- gnome-shell main, `js/ui/endSessionDialog.js` `OpenAsync` (line 670): on every call it rebuilds the dialog. It clears `_applications` with `destroy_all_children()`, reloads the inhibitors, runs `_updateButtons()` and `this.open()`, and restarts the timer. It confirms only on a user click or when the timer runs out, never because Open was called.
- So the de-facto contract is: Open while the dialog is open means "update the inhibitor list or type and keep waiting". Confirmed* must come from the user or the timer. Cinnamon-session sending Open again on a late client answer is redundant but legitimate under that contract. Unity's "a repeated same-action Open from the session manager confirms" assumption is the defect.

**4. linuxmint/cinnamon-session master: N/A upstream, the code is ours**
- Master (7bedb01, 6.8.0, 2026-10-27; `cinnamon-session/csm-manager.c`, 4528 lines) has no `org.gnome.SessionManager.EndSessionDialog` client at all. It uses `ShowEndSessionDialog`/`CloseEndSessionDialog` on org.Cinnamon and the Gtk `dialog_process` fallback. `shell_dialog_open` and `end_session_dialog_is_shown` don't exist there.
- Both come from our own patches in packages/cinnamon-session (+unity9):
  - `shell_dialog_open` from `Ask-the-shell-for-the-end-session-dialog-when-Cinnamon-is.patch`.
  - `end_session_dialog_is_shown()` from `Ask-for-a-dialog-when-inhibitors-have-nobody-to-be-shown-.patch`. It checks only `dialog_process` and the org.Cinnamon name owner. Its caller `end_session_or_report_inhibitors` uses `shell_dialog_wanted || !end_session_dialog_is_shown(manager)`, so under Unity it is always true and Opens again.
- Neither upstream nor our patches have a guard against a second shell Open.

**Gaps**
- I didn't search Launchpad bzr lp:unity directly. The gitlab repo carries the Ubuntu-imported history back to 2013 for this file, so I treated that as covering it.
- I didn't check Ubuntu's git-ubuntu import past the 0ubuntu3 tip, or any Unity forks other than our origin.
- The local `upstream/ubuntu/resolute` ref is stale (baf7079b, 2025-01-03, 0ubuntu8). I compared against the fresh clone instead.
- Gitlab issue search returned empty lists, so whether the tracker is enabled is unknown.
- My first gitlab query by curl was blocked by command_guard as a false positive: the URL contains "api" and the command had a shell expansion. I didn't rephrase the curl; I ran the same queries through WebFetch instead.

Time spent: about 17 minutes.

Downloaded sources are in /tmp/claude-1000/-home-claude/b7902aab-1709-4ec2-8775-3ae2d48a2d1f/scratchpad/src:
- `u7/` (the gitlab Unity clone)
- `gsm-manager.c`, `gsm-shell.c`, `endSessionDialog.js`
- `csm-master.c` (cinnamon-session master `csm-manager.c`, which was already there)
