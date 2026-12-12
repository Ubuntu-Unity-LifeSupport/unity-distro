# Verifier: unity 7.7.1+26.04.20260306-0ubuntu3+unity18, UNITY-20261212-003 (2026-12-12)

The Verifier was an independent subagent working read-only. It did not touch target2.

Verdict at cc3e71e9: **PASS**, REVIEWED (not INDEPENDENTLY_REPRODUCED).

1. **Fix and layer.**
   - On unpatched +unity17, Show's grabs are refused and nothing retries after light-locker releases them (logs/04,
     logs/05-bt-away2.txt).
   - On +unity18:
     - logs/16 (Ctrl+Alt+F8): the first try is refused at 14:48:35.85 (bt clock, local time). No compiz grab call
       follows for about 19 s while the session is locked. Then GrabInput gets 0/0 from DBusProxy::OnPropertyChanged
       0.49 s after light-locker releases its grabs. Focus moves to the dialog and Escape closes it.
     - logs/10 and logs/14 show the same pattern. In logs/14, Enter ends the session.
   - The layer is right: SessionController dropped GrabPointerAdd/GrabKeyboardAdd's result. In nux a refused grab never
     goes on the stack (WindowCompositor.cpp:2333-2353, 2400-2455), so IsIn*GrabStack is a valid test.
   - Gap: the Ctrl+Alt+F8 failure on +unity17 is inferred, not measured.
2. **Lifecycle: no defect found.**
   - The timer re-arming from its own callback is safe (GLibSource.cpp:33-39, 113-130).
   - Hide and CloseWindow reset the timer. While the dialog fades out, WantsGrab is false.
   - The view_window_ null paths are guarded by Visible().
   - regrab_timeout_ is the last member, so it is destroyed first. The connections use track_obj.
   - Only the missing grab is requested. The refocus runs only when the keyboard grab is newly obtained.
   - A stale LockedHint, or a logind proxy that is not connected, means no retry. That is not a regression, because the
     first try is unchanged.
3. **Foreground path: unchanged.** logs/12 and logs/03 have the same X call sequence.
4. **lockfg:** the patch does nothing there (WantsGrab is false while both grabs are held). The behaviour predates the
   patch.
5. **Version and changelog: correct.** +unity18 > +unity17 (dpkg --compare-versions), and +unity17 is the live one. The
   changelog trailer is in UTC. The commit author is NeiroNext, with no Signed-off-by.
6. **Build and tests.**
   - The 5 installed debs (logs/08) match build-unity18/ and its manifest. The source is cc3e71e9.
   - compiz maps the new libraries, and no unity mapping is marked deleted (logs/17).
   - Unit tests, read from the sbuild log:
     - session-controller: 20 passed;
     - session-view: 20 passed;
     - gnome-session-manager: 64 passed;
     - 0 failed and 0 skipped; every exit status 0.

     They run non-embedded, so the retry code is not exercised by them.
7. **Claims the logs did not support at review time, all minor, since corrected in the card and target-test.txt:**
   - logs/16 did not record the locked-VT screen, the return to the greeter or the keystroke. These are now in
     logs/16-side-observations.txt with the screenshots.
   - The release time in logs/11 is not traced; only its bounds are known.
   - The kick in logs/10 is a logind property change, and LockedHint is inferred from timing.
   - Not run: a repeated request after the unlock, Logout(0) while a retry is pending, and a mouse click. These are
     covered by code review only, as noted in the target test's limitations.
