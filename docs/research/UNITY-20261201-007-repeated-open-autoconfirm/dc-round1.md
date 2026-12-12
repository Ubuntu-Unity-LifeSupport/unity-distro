# Design Challenger, round 1 (2026-12-02)

An ephemeral general-purpose subagent, read-only.

VERDICT: REVISE

The diagnosis holds up. Facts 3 to 6 check out against the code: the re-Open condition is at csm-manager.c:1409 with `end_session_dialog_is_shown` at :4088-4100; Unity's confirm branch is at GnomeSessionManager.cpp:427-445; every dialog button goes through `Manager::Logout/Reboot/Shutdown` (SessionView.cpp:231, 264, 268, 275); and `close_end_session_dialog` never reaches `org.gnome.Shell`. `pending_is_own_` is the right discriminator (Q1). The design as written still has four blocking holes.

**Blocking**

1. **Point 5 combined with point 4 makes logout impossible and hides Unity's own dialogs.** cinnamon-session's `cancel_end_session` runs for Unity's own `Canceled` signal too (`on_shell_dialog_signal`, csm-manager.c:4341-4343), so point 5 would send Close for cancels that Unity started itself.
   - **(a) The dialog vanishes on a plain external request.** External Logout(0) (or Reboot/Shutdown) with no inhibitors: the Open handler emits `Canceled` and then shows the dialog (GnomeSessionManager.cpp:413, :416). cinnamon-session cancels, sends Close, and Unity's Close emits `cancel_requested`, which hides the dialog (SessionController.cpp:56, :186-194). The dialog flashes and disappears.
   - **(b) The user's click loops forever while an inhibitor is held.** `EnsureCancelPendingAction` (:828) emits `Canceled`, cinnamon-session cancels and sends Close, and that Close reaches Unity before Unity's Logout(1) is handled (both are ordered on cinnamon-session's connection). With point 4 the Close clears the own `pending_action_` and `inhibitors_shown_`. The Open for the click then arrives with nothing pending, is taken as external, and the dialog comes back. Every click repeats this.
   - **Required:** send Close only when the cancel did not come from the shell's `Canceled` signal (a flag or parameter set on the `on_shell_dialog_signal` path). gnome-session does the same: Close only on a non-shell cancel (gsm-manager.c:2457-2460), never on the shell's Canceled (:2242-2246). Q3: point 5 is still needed, because Unity cannot observe a cancel any other way. A Close cannot land on a "still opening" dialog: `open_shell_dialog` is a synchronous call (:4406), so nothing in cinnamon-session runs during it. The real interaction is the `Canceled` that Unity emits inside its own Open handler (:389, :413).

2. **The :418 branch leaves the request marked own, so a repeated Open still auto-confirms.** Sequence: Unity's own Logout/Reboot hits a JIT or app inhibitor; :418 shows the dialog and sets `inhibitors_shown_ = true` (:461) while `pending_is_own_` stays TRUE. A late client answer then sends a repeated Open, which goes to the confirm branch and logs out with no click. This is the same bug through the indicator/own path.
   - **Required:** set `pending_is_own_ = false` in :418. The user's click re-requests through `GnomeManager::Logout`, and that request's Open confirms (`inhibitors_shown_` survives `Impl::CancelAction`, :497-501).

3. **The non-interactive branch (:392-400) sets `pending_action_` for an external request and relies on falling through to the confirm branch.** Point 1 does not mark it own. Taken literally, non-interactive mode stops confirming: the session would sit in QUERY_END_SESSION for good, and the existing ImmediateLogout/ImmediateShutdown tests would fail.
   - **Required:** at :399, set `pending_is_own_ = true` or confirm directly.

4. **The table's "logout only on a click" claim is false when the inhibitors go away.** cinnamon-session re-enters on a late answer and ends the session as soon as nothing inhibits (`end_session_or_report_inhibitors` :1380-1384; the answer removes the JIT inhibitor at :3237, then :3241). Example: Logout(0), a client slower than the 1 s query timer (:1579) shows "Not responding", the client answers, and the session ends with no click, even though Logout(0) asked for confirmation. The same happens when an app drops its inhibitor and any late answer follows. gnome-session keeps a NORMAL request waiting (gsm-manager.c:633-638). This also answers check 3: Unity's dialog still lets the user confirm (the click is an own request, and with no inhibitors cinnamon-session ends the session without another Open), but cinnamon-session may end the session first.
   - **Required, one of:**
     - in cinnamon-session, while `shell_dialog_open` is TRUE and `logout_mode` is NORMAL, a re-entry must not call `end_phase`;
     - or take a follow-up ID from C and narrow the claim.

**Non-blocking**

5. **Q2, the Close race.** Once point 5 is limited as in #1, a Close can arrive between Unity's request and its Open only for a real non-shell cancel (an XSMP cancel at :3191, or 2B). Clearing the pending action then is correct. If the user clicks at the moment a client cancels, the result is one extra dialog, which is safe. Using "SM call in flight" as the discriminator would not work: the Open can arrive before the Logout reply (the reply is sent after `end_phase`, :2402; with no clients the Open is synchronous) or after it.

6. **Races to document, all benign:**
   - A click during an in-flight repeated Open confirms the old request; cinnamon-session ignores that because `Canceled` came first and cleared `shell_dialog_open`. The user sees one extra dialog.
   - Cancel during an in-flight repeated Open leaves a "ghost" external dialog for a request that was already cancelled. It never confirms, and a click starts a new request.

7. **The stale-drop rule (:389) emits `Canceled`, and cinnamon-session applies it to the request whose Open is being handled.** With ghost external pendings, this now fires on the next request for a different action. Consider clearing a stale external pending without emitting `Canceled`.

8. **Close handler (:450-453).** Emit `cancel_requested` only when a session-manager dialog is up (an external request pending). Otherwise an unrelated client cancel hides a Unity-only RequestLogout dialog (SessionDBusManager.cpp:128-130).

9. **The refresh rule is effectively dead code, which is fine.** A repeated Open always carries inhibitors: after the first Open clears `shell_dialog_wanted`, cinnamon-session only re-Opens when logout is inhibited (:1380, :4391-4393), and an external pending is only set with inhibitors. Even if the rule fires, `Show` returns early when the view is already visible with the same mode and inhibitors (SessionController.cpp:93-95). It would bring back a view that is fading out after a button press, but only when the inhibitor flag differs.

10. **Line references.** In the patched tree, `cancel_end_session` is at :1134 and `close_end_session_dialog` at :4153, not :1078 and :4009. The 6.4.2-1+unity8 references in the part 2 design also differ. Please reconcile them.

11. **-006 is not fully covered.** An own pending can also outlive a request that ends with neither an Open nor `cancel_end_session`, for example the forced-Gtk-dialog path (`launch_gtk_dialog` in `show_end_session_dialog`). Note it or add a Unity-side expiry.

12. **Overlap with part 2.** No conflict. The 2B unattended cancel goes through `cancel_end_session` from a non-shell origin, so the limited point 5 still sends Close there, which is correct. Keep 2B's `shell_dialog_open` exception: it avoids cancelling while a foreground dialog is up. The renumbering to +unity10/+unity11 needs C's agreement.

**Tests: add or fix (all keyboard-only)**

- **T6:** external Logout(0) with no inhibitors. The dialog stays for at least 10 s, then Enter logs out (regression for #1a).
- **T7:** app inhibitor plus the limited point 5. A single Enter on Log Out logs out, with no loop (#1b).
- **T8:** own logout via `com.canonical.Unity.Session.Logout` with an app inhibitor plus a late client. No auto-confirm (#2).
- **T9:** Logout(0) with only a slow client. Shows the outcome for #4.
- **T2:** "a click" should be the Enter key.
- **T4:** first show on +unity15 that it does auto-confirm (the control), and that the XSMP cancel actually reaches `cancel_end_session`.
- **Unit tests:** repeated external Open does not confirm; :418 followed by a repeated Open does not confirm; Close clears an own pending; non-interactive mode still confirms; SeenInhibitorsAreConfirmed, InhibitorsSeenThenCancelledAreShownAgain and ImmediateLogout still pass.

**Q4:** No Unity UI path relies on a repeated Open confirming. The lock screen, indicator and dialog buttons all go through own requests or `EnsureCancelPendingAction`. When the session is locked, the LOGOUT view has no buttons and cancels itself (SessionView.cpp:220-221, :281-285).
