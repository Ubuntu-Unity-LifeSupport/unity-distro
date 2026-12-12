# UNITY-20261201-007 + UNITY-20261201-006: a repeated end-session Open must not confirm; a cancelled request must not stay pending

Agent B, 2026-12-02. **Round 3**, for the Design Challenger. Rounds 1 and 2 were REVISE (dc-round1.md, dc-round2.md); the round-3 changes are in the section "Round 3" at the end, and they replace the points they name. No code yet.

Line numbers refer to live sources:
- unity +unity15 (`ca2287d6`, `UnityCore/GnomeSessionManager.cpp`, `shutdown/SessionView.cpp`);
- cinnamon-session +unity9 (2e3bd31, patched tree).

Version order (C, 2026-12-02): A's K2 (UNITY-20261129-003) takes unity +unity16, so this change builds on K2's
published commit as **unity +unity17**.

## Facts

1. **Reproduced in the foreground** (logs/02; live stack, cinnamon-session +unity9, unity +unity15).
   - An app logout inhibitor is held, and Logout(1) opens Unity's dialog.
   - An XSMP client answers the query 5 s late. About 0.1 s after that answer the session ends, with no key sent and
     the inhibitor still registered.
   - Control (UNITY-20261017-003 logs/08): with the inhibitor alone, the dialog stays and the session waits.
2. **The switched-away return** of UNITY-20261129-001 P3 (logs/15 on +unity9, logs/23 on +unity8) is the same path:
   compiz's late answer, when the user comes back, is the late client.
3. **cinnamon-session sends Open again on every re-entry.**
   - `end_session_or_report_inhibitors` asks the shell when `shell_dialog_wanted || ! end_session_dialog_is_shown`.
   - `end_session_dialog_is_shown` (:4088-4100) ignores `shell_dialog_open`.
   - With `query_clients` empty after the query, every late answer or client exit calls `query_end_session_complete`
     again.
4. **A repeated Open is allowed by the de-facto protocol** (upstream-sweep.md).
   - gnome-session sends Open again on every inhibitor add or remove, to refresh the dialog
     (`gsm-shell.c` `on_need_end_session_dialog_update`; `gsm-manager.c` `on_store_inhibitor_removed`).
   - gnome-shell's `OpenAsync` rebuilds the dialog and confirms only on a click or when its timer runs out.
   - So a second Open from cinnamon-session is redundant but legitimate. **The defect is Unity's.**
5. **Unity's Open handler** (:359-447) uses `pending_action_` for two things:
   - **(a) Unity's own request.** The dialog's buttons (`SessionView.cpp`:231 and the others) call
     `GnomeManager::Logout/Reboot/Shutdown` (:828-904). These call `EnsureCancelPendingAction`, set `pending_action_`,
     then call the session manager. The session manager's Open for that action is the confirmation.
   - **(b) An external request.** A first Open with inhibitors sets `pending_action_ = action` and shows the dialog,
     with `inhibitors_shown_ = true`.

   A repeated Open for (b) falls into (a)'s confirm branch (:427-445). The stale-drop rule (:378-390) does not apply
   to the same action from the same sender. Our +unity15 commits (31bf416e, e2effde9, 5521ac19) do not cover this case.
6. **UNITY-20261201-006.** If an own request (a) is cancelled without an Open (for example, cinnamon-session refuses
   it, or the +unity9/part-2 path cancels it), `pending_action_` stays set.
   - cinnamon-session's `cancel_end_session` (:1134) and `close_end_session_dialog` (:4153) never tell
     Unity: Close is sent only to Cinnamon or the Gtk dialog.
   - A later external request for the same action, from the session manager, is then confirmed at once.
   - Unity's Close handler (:450-453) does not reset `pending_action_` either.

7. **cinnamon-session's `cancel_end_session` also runs for Unity's own Canceled signal** (`on_shell_dialog_signal`,
   :4341-4343). gnome-session sends Close only for a cancel that did not come from the shell (gsm-manager.c:2457-2460),
   never for the shell's Canceled (:2242-2246). (DC round 1, #1.)
8. **cinnamon-session ends a held NORMAL request with no click when its inhibitors go away.** A re-entry with nothing
   inhibiting takes the `end_phase` early return (:1380-1384). gnome-session keeps a NORMAL request waiting for the
   shell's answer (gsm-manager.c:633-638). (DC round 1, #4.)

## Design (round 2)

### Unity (+unity17), `GnomeSessionManager.cpp`

1. **Own versus external.** A new `bool pending_is_own_`, which says whether the pending action is Unity's own
   request (its Open is the confirmation) or an external request (its dialog waits for the user).

   | where | `pending_is_own_` |
   |---|---|
   | `GnomeManager::Logout/Reboot/Shutdown` (:828-904), where they set `pending_action_` | TRUE |
   | the non-interactive branch (:392-400): it is meant to proceed at once | TRUE (DC #3) |
   | the Open handler, setting `pending_action_` for an external request with inhibitors (:409) | FALSE |
   | the :418 branch (an own request found inhibited; the dialog shows them). The user's click re-requests through `GnomeManager::*`, which marks it own again, and its Open confirms, because `inhibitors_shown_` survives `Impl::CancelAction` | **FALSE** (DC #2) |
   | every place `pending_action_` becomes NONE (`ConfirmLogout/Reboot/Shutdown`, `CancelAction`, Close) | FALSE |

2. **A repeated Open never confirms an external request.** When `pending_action_ == action && ! pending_is_own_`,
   the Open is a refresh:
   - `RequestDialog (action, has_inibitors)` only if `has_inibitors != inhibitors_shown_`; otherwise nothing;
   - log "Refreshing the end-session dialog for action N";
   - never Confirm.

   The confirm branch (:427-445) needs `pending_is_own_`. As DC #9 notes, the refresh rarely fires: a repeated Open
   carries inhibitors, and `SessionController::Show` returns early for the same view (:93-95).
3. **The stale-drop rule** (:378-390). For an *external* stale pending, clear it without emitting Canceled, because
   cinnamon-session would apply that Canceled to the request whose Open is being handled. For an own stale pending,
   keep today's Canceled. (DC #7)
4. **Close** (:450-453; UNITY-20261201-006):
   - clear `pending_action_`, `pending_is_own_` and `inhibitors_shown_`, without emitting Canceled;
   - emit `cancel_requested`, which hides the dialog, only if an *external* request was pending, that is, a session
     manager dialog is up. A Unity-only RequestLogout dialog (SessionDBusManager.cpp:128-130) stays (DC #8);
   - `Closed` is emitted as today.

### cinnamon-session (+unity10)

5. **Close only for a cancel that did not come from the shell** (DC #1).
   - `cancel_end_session` gets a `from_shell` flag. Only `on_shell_dialog_signal`'s Canceled path passes TRUE.
   - When `! from_shell` and the shell proxy has an owner, cinnamon-session calls the shell's Close asynchronously,
     fire-and-forget.
   - In both cases `shell_dialog_open` is cleared.
   - This matches gnome-session. It closes -006 for the cancels Unity cannot otherwise see: an XSMP
     InteractDone(cancel), a D-Bus cancel, part 2's 2B.
   - A Close cannot land on a dialog that is still opening, because `open_shell_dialog` is synchronous (:4406)
     (DC round 1, answer to question 3).
6. **A held NORMAL request waits for the shell's answer** (DC #4).
   - In `end_session_or_report_inhibitors`: when `shell_dialog_open` is TRUE and `logout_mode` is NORMAL, a re-entry
     with nothing inhibiting does **not** call `end_phase`.
   - It calls `open_shell_dialog` again, so Unity's dialog drops its inhibitor list (a refresh), and waits for
     Confirmed*/Canceled. That is gnome-session's behaviour (gsm-manager.c:633-638).
   - NO_CONFIRMATION (Logout(1)) and FORCE are unchanged: with nothing inhibiting they go on, as gnome-session's do.
7. **No "single Open" guard.** A repeated Open is a legitimate refresh (fact 4).

**Versions** (C to confirm): cinnamon-session points 5-6 as **+unity10**, and part 2 of UNITY-20261017-003 moves to
+unity11. Unity points 1-4 as +unity17 on K2's +unity16.

### Remaining -006 gap (documented)

- An own pending can outlive a request that ends with neither an Open nor `cancel_end_session`, for example the
  forced-Gtk-dialog setting (`KEY_FORCE_GTK_END_SESSION`, which goes to `launch_gtk_dialog`).
- That setting is not used in Unity sessions (default false).
- A later external request for the same action would then be confirmed. Recorded, not fixed, here (DC #11).

### Races (documented; all benign, DC #6)

- A click during an in-flight repeated Open: the old request's Confirm is ignored by cinnamon-session (Canceled came
  first); the user sees one extra dialog.
- A cancel during an in-flight repeated Open leaves a dialog for an already-cancelled request. It never confirms, and
  a click starts a new request.

### Overlap with part 2 (UNITY-20261017-003)

There is no conflict (DC #12):
- 2B's unattended cancel is a non-shell cancel, so point 5 sends Close there, which is correct.
- 2B keeps its `shell_dialog_open` exception.

## Expected behaviour

| case | today | after |
|---|---|---|
| foreground: app inhibitor and a late client answer (logs/02) | logout with no click | the dialog stays; logout on Enter |
| switched-away return with an app inhibitor (UNITY-20261129-001 P3) | logout with no click | the dialog is up on return; logout on Enter |
| own request (indicator or `com.canonical.Unity.Session.Logout`) with an app inhibitor and a late client | logout with no click | no auto-confirm; logout on Enter |
| the user presses Log Out in Unity's dialog while an inhibitor is held | logout | logout, with one Enter and no loop |
| external Logout(0) with no inhibitors | dialog, then logout on a click | unchanged; the dialog stays |
| Logout(0) with only a slow client ("Not responding"), which then answers | logout with no click | the dialog waits for the click (point 6) |
| Logout(1) with an inhibitor that is released | logout | logout (unchanged, NO_CONFIRMATION) |
| an own request cancelled by an XSMP client, then an external Logout(0) | auto-confirmed | dialog shown |
| non-interactive mode, no inhibitors | proceeds | proceeds |

## Tests (target2, keyboard only)

| # | test |
|---|---|
| T1 | logs/02's case: no logout for 30 s; Enter on Log Out logs out |
| T2 | the switched-away return with an app inhibitor: the dialog is up on return and the session waits; Enter logs out |
| T3 | the indicator's own Log Out (power-off/logout action over D-Bus) with an inhibitor: the dialog lists it; Enter logs out |
| T4 | -006: first on +unity15 as the control (auto-confirm, and the XSMP cancel reaching `cancel_end_session` in the journal); then on the fix: an own request cancelled by `InteractDone(cancel=True)`, then an external Logout(0): the dialog is shown |
| T6 | external Logout(0), no inhibitors: the dialog stays at least 10 s; Enter logs out (DC #1a) |
| T7 | app inhibitor: a single Enter on Log Out logs out, with no loop (DC #1b) |
| T8 | an own logout via `com.canonical.Unity.Session.Logout` with an app inhibitor and a late client: no auto-confirm (DC #2) |
| T9 | Logout(0) with only a slow client: the dialog waits (point 6) |
| T5 | regressions: a foreground Logout(1) with no inhibitors; non-interactive mode (`suppress-logout-restart-shutdown`); UNITY-20261129-001's P1 and P7 |

**Unity unit tests** (`tests/test_gnome_session_manager.cpp`):
- a repeated external Open does not confirm;
- :418 followed by a repeated Open does not confirm;
- Close clears an own pending;
- non-interactive mode still confirms;
- a stale external pending is dropped without Canceled;
- the existing SeenInhibitorsAreConfirmed, InhibitorsSeenThenCancelledAreShownAgain and ImmediateLogout still pass.

## Questions for the Challenger (round 2)

1. Point 6: is "shell_dialog_open + NORMAL → wait" safe with Unity's own requests? Which logout_mode does Unity's
   `GnomeManager::Logout` ask for, and does its confirming Open always clear `shell_dialog_open` before a re-entry?
2. Point 3: is clearing an external stale pending without Canceled right in every case?
3. Anything else blocking?

## Round-1 findings and where they are answered

| # | answer |
|---|---|
| 1 | point 5: Close only for a non-shell cancel (`from_shell`); T6, T7 |
| 2 | point 1: :418 sets `pending_is_own_ = FALSE`; T8 |
| 3 | point 1: the non-interactive branch sets it TRUE; unit test |
| 4 | point 6 (NORMAL waits); T9 |
| 5 | answered in point 5 (a Close between request and Open only for a real non-shell cancel) |
| 6 | the Races section |
| 7 | point 3 |
| 8 | point 4 |
| 9 | noted in point 2 |
| 10 | line numbers corrected (fact 6; patched-tree numbers throughout) |
| 11 | the Remaining -006 gap section |
| 12 | the Overlap section |


## Round 3 (replaces the named points; answers dc-round2.md)

**R3-1: the pending action has three kinds** (replaces point 1's flag; DC round 2, #1 option (a)).
`pending_kind_` is one of OWN, OWN_INHIBITED and EXTERNAL. The invariant: **every assignment of a non-NONE
`pending_action_` also assigns `pending_kind_`.** Clearing the action needs no matching rule (DC #7).

| where | kind |
|---|---|
| `GnomeManager::Logout/Reboot/Shutdown` | OWN |
| the non-interactive branch (:392-400) | OWN |
| the :418 branch: an OWN request whose Open carries inhibitors | OWN_INHIBITED |
| the Open handler for an external request with inhibitors (:409) | EXTERNAL |

**A repeated Open of the pending action**, in the order checked, before the :418 and confirm branches (DC #6):

| kind | the Open carries inhibitors | the Open carries none |
|---|---|---|
| EXTERNAL | refresh: `RequestDialog` only if the inhibitor flag changed; never confirm | refresh (the dialog loses its inhibitor list); waits for the user |
| OWN_INHIBITED | refresh only, never confirm (round-1 #2 stays fixed) | **confirm**: the user already confirmed this request, and nothing inhibits it any more |
| OWN | the :418 branch (show the inhibitors, become OWN_INHIBITED) | confirm, as today |

So an own Restart or Shut Down, with a client slower than 1 s that then answers, goes ahead without a second Enter,
exactly as an own Log Out does.

**R3-2: in non-interactive mode** an external request (EXTERNAL, which needs inhibitors) whose inhibitors go away now
waits for a click; today it ends (DC #6). That is the consequence of "only the user confirms an external request". It
is stated in Expected behaviour.

**R3-3: point 5's placement and scope** (DC #3, #4).
- The Close is sent after `cancel_end_session`'s early returns (`phase < QUERY_END_SESSION`, `terminating`), next to
  `close_end_session_dialog`.
- It does not depend on `shell_dialog_open`: -006's own `Logout(1)` has it FALSE.
- `cancel_end_session` also clears `shell_dialog_wanted`. Today an own Reboot cancelled before its Open leaves it TRUE,
  and a later `Logout(1)` would then get an Open.

Classified callers:

| caller | `from_shell` |
|---|---|
| :4342, the shell's Canceled | TRUE |
| :3194, an XSMP or D-Bus client cancel | FALSE |
| :2817, the dialog interface's Cancel | FALSE |
| :4213, `launch_gtk_dialog`'s recovery | FALSE |
| part 2's 2B | FALSE |

**R3-4: point 6's code shape** (DC #5).
- Inside the :1380 early return: if `shell_dialog_open && logout_mode == NORMAL`, fall through to the shell Open,
  which already sends an empty inhibitor list when nothing inhibits (:4396-4398); otherwise `end_phase`.
- It does not fire under the terminate latch: terminate clears `shell_dialog_open` and sets FORCE.

**R3-5: more races, benign** (DC #5, #8).
- A client answer queued just before a confirming Confirmed* re-enters first: the extra Open briefly shows a dialog,
  then the Confirmed* (queued first) wins.
- An Open from a sender other than the session manager, with inhibitors, while cinnamon-session holds an external
  request: the silent stale-drop leaves cinnamon-session in QUERY, and later refreshes may switch the dialog back and
  forth until the user's next click or Cancel.

**R3-6: unit tests** (DC #9).
- The existing `CancelRequested` test (test_gnome_session_manager.cpp:1275-1290) is rewritten with an EXTERNAL pending
  first.
- New tests:
  - Close with nothing pending, or with an OWN pending, emits no `cancel_requested`;
  - Close never emits Canceled;
  - a refresh with changed inhibitors calls `RequestDialog`, and one with the same inhibitors emits nothing;
  - EXTERNAL plus a repeated Open never confirms;
  - OWN_INHIBITED plus a repeated Open with inhibitors does not confirm, and without inhibitors it confirms;
  - non-interactive mode still confirms;
  - a stale EXTERNAL is dropped without Canceled.
- The existing `StalePendingActionDoesNotBlockRequests`, `SeenInhibitorsAreConfirmed`,
  `InhibitorsSeenThenCancelledAreShownAgain` and `ImmediateLogout` must pass.

**R3-7: target tests added** (DC #2, #10). Setup checks `org.cinnamon.SessionManager logout-prompt` = true (the
default); otherwise Logout(0) sends no Open.

Unity's dialog focuses a different button per mode (SessionView.cpp):
- LOGOUT mode focuses Log Out;
- the SHUTDOWN mode that a reboot or shutdown request opens focuses Shut Down;
- FULL mode focuses nothing.

| # | test (exact keys) |
|---|---|
| T10 | own Shut Down (the indicator's power-off action over D-Bus; then Enter on the focused Shut Down) with an XSMP client answering 3 s late: one Enter is enough, the guest powers off (a real poweroff, then a cold cycle: wait for `safe_to_snapshot`, then `start_vm`) |
| T11 | own Restart up to the dialog: open SHUTDOWN mode, then Right to Restart (to be checked on screen), then Escape: the request is cancelled, the session runs on (no reboot from inside the guest) |
| T12 | external RequestShutdown in the foreground with an app inhibitor and a late client: no poweroff without Enter; then Enter on Shut Down powers off (cold cycle) |

**R3-8: rebase onto K2.** After A's K2 (+unity16) is published, the Unity line references are redone, and it is
checked whether K2 touches GnomeSessionManager.cpp or SessionController.cpp (A said no C++).

**Expected behaviour, additional rows:**

| case | today | after |
|---|---|---|
| own Restart or Shut Down with a client slower than 1 s that then answers | proceeds | proceeds without a second Enter (OWN_INHIBITED, no inhibitors) |
| own Restart or Shut Down whose Open carries an app inhibitor, then a late client answer | proceeds with no further click | refresh; waits for Enter |
| non-interactive mode: an external request whose inhibitors go away | ends | waits for a click |

**Round-2 findings:**

| # | answer |
|---|---|
| 1 | R3-1 (option (a)), T10 |
| 2 | R3-7 (T10-T12, key sequences) |
| 3 | R3-3 |
| 4 | R3-3 |
| 5 | R3-4, R3-5 |
| 6 | R3-1 ordering, R3-2 |
| 7 | R3-1 invariant |
| 8 | R3-5 |
| 9 | R3-6 |
| 10 | R3-7 setup check |
| 11 | R3-8 |


## Round 3: APPROVE (dc-round3.md), with these conditions folded in before code

1. **The keys in T10-T12 are corrected** (the round-3 claim about SHUTDOWN mode was wrong).
   - `reboot_requested` opens SHUTDOWN mode, which focuses Shut Down. `shutdown_requested`, and an Open of type 1, open
     **FULL** mode, which focuses the view itself (SessionController.cpp:44-50, SessionView.cpp:262-270). In FULL mode
     **Right, then Enter** reaches Shut Down (the last button, SessionView.cpp:343-354).
     **Corrected on target, 2026-12-12 (README, "Combined target2 run"; logs/34, logs/35):** both key notes are wrong.
     - SHUTDOWN mode (the indicator's power-off) opens with Shut Down focused, and Right wraps to Restart, so
       "Right, Enter" restarts. Enter alone confirms Shut Down.
     - In FULL mode Right focuses Lock, the first button; Shut Down is four Rights away.
     - The screenshots before each key are logs/34-T10-dialog-before-keys.png, logs/35-T12-right-focuses-lock.png and
       logs/35-T12-shutdown-focused.png.
   - **T10:** the indicator's power-off action (`RequestShutdown`) with an XSMP client 3 s late; Right, Enter. One
     confirmation is enough, and the guest powers off (cold cycle).
   - **T11 (replaced):**
     1. Hold an app inhibitor and start a late XSMP client.
     2. Call `RequestReboot`; SHUTDOWN mode opens.
     3. Press Left to Restart, then Enter.
     4. The own Reboot's Open lists the inhibitor and takes the :418 path, so the dialog comes back, now
        OWN_INHIBITED.
     5. When the late client answers: only a refresh, no reboot.
     6. Escape: the request is cancelled and the session runs on.
   - **T12:** an external `org.gnome.SessionManager.Shutdown`, sent over gdbus to cinnamon-session, with an app
     inhibitor and a late client: no poweroff without a key; then Right, Enter powers off (cold cycle). Unity's own
     `com.canonical.Unity.Session.RequestShutdown` never reaches the session manager, so it is not an external request.
2. **Close** emits `cancel_requested` when `pending_action_ != NONE` and the kind is EXTERNAL or OWN_INHIBITED. The
   kind is tested before it is cleared. Close never emits Canceled.
3. **The stale-drop rule** is silent for EXTERNAL and OWN_INHIBITED, and keeps Canceled only for OWN.
   **Changed in round 4 (dc-round4.md):** it is silent only when the caller is the session manager. Any other caller
   replaces the request, so Canceled is sent for every kind. The R3-5 bullet about an Open from another sender leaving
   cinnamon-session in QUERY no longer applies.
4. **The OWN row with inhibitors keeps :418's `! inhibitors_shown_` guard.** With `inhibitors_shown_` TRUE it confirms:
   that is the T7 click-through, since `Impl::CancelAction` does not reset the flag.
5. **Unit tests:**
   - the R3-6 list;
   - Close with OWN_INHIBITED (emits `cancel_requested`, no Canceled);
   - a stale OWN_INHIBITED is dropped silently;
   - OWN with inhibitors and `inhibitors_shown_` TRUE confirms.

   These existing tests must still pass: `PendingActionIsNotConfirmedByOtherCallers`,
   `UnseenInhibitorsAreShownBeforeConfirming`, `ImmediateShutdown`, `ImmediateReboot`,
   `StalePendingActionDoesNotBlockRequests`, `SeenInhibitorsAreConfirmed`, `InhibitorsSeenThenCancelledAreShownAgain`
   and `ImmediateLogout`.
6. **Every assignment** of a non-NONE `pending_action_` sets `pending_kind_`, including the non-interactive branch.
7. **After the rebase onto K2:** redo the line references and recheck SessionController.cpp:44-50.

**Recorded limitation** (unchanged from today, out of scope): `inhibitors_shown_` is one flag, not a set. A user who saw
only "Not responding" and then clicks can confirm past an app inhibitor that appears later.
