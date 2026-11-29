# UNITY-20261017-002 proposal: what to do about compiz's silence on XSMP while switched away

Agent B, 2026-11-29. **Round 2**, for the Design Challenger. Round 1 was REVISE; the table at the end says where each
finding is answered. No code exists, and none is proposed in this round beyond a direction. The facts are in this card's README, "The blocked call and its cause".

## The facts the choice rests on

1. Xorg's AIGLX calls `IgnoreClient()` on every client that has made a GLX request, at VT leave, and resumes them at VT
   enter (`glx/glxdri2.c`:806, `glx/glxext.c`:652). The return is measured in README, "Return to the session"
   (round-1 #1). This is xorg-server's documented behaviour for the DRI2 GL
   provider. It is not a VM or vmwgfx effect: llvmpipe gives the same result.
2. While ignored, none of compiz's X requests are read. Its main thread blocks at the first request that needs a
   reply. Here that is `XSync` in `CompositeScreen::handlePaintTimeout()`, within about 2 s of the switch. Any other round trip
   would block the same way.
3. compiz handles XSMP (`src/session.cpp`) on that same main loop: the ICE watch fd, then `IceProcessMessages`, then
   `saveYourselfCallback`. That callback emits `sessionEvent` to plugins (the `session` plugin reads X properties to
   save window state), then calls `SmcSaveYourselfDone`. So nothing on the XSMP path can run while the loop is
   blocked, and parts of it need X themselves.
4. The user-visible effect, a background logout that waits for compiz, is bounded since cinnamon-session +unity8, to
   **about 62 s** (UNITY-20261013-009 README, logs/16; round-1 #2):
   - the 30 s query grace of an inactive session;
   - "failed to reply";
   - END_SESSION, where compiz does not answer the second SaveYourself either, so that phase waits out its own 30 s
     timeout.

   Measured again on 2026-11-29: the session ends, and compiz stays blocked until its X server goes.
5. Foreground (active VT) logouts are unaffected: compiz answers within about 1 s (17.10 logs).

## Options

**A. No compiz change; record the cause, and close as a known upstream behaviour (recommended).**
- The block is the X server's policy, and compiz cannot make X requests while suspended. No change in compiz restores
  normal behaviour. A change could at best let compiz answer the session manager without X.
- The consequence is already bounded by +unity8.
- Cost: a background logout takes about 62 s instead of about 1 s, and compiz lingers until Xorg ends. Nobody is at
  that seat at the time.
- A note in DECISIONS (fact 1) prevents a future task from looking for a compiz or vmwgfx bug here.

**B. compiz answers XSMP from its own thread.**
- `iceInit` would move the ICE connection to a dedicated thread with its own GMainContext.
- In that thread, a shutdown SaveYourself would be answered with `SaveYourselfDone(True)` at once, without
  `sessionEvent`. Die would `_exit(0)`, as `dieCallback` already does.
- Pros: the session manager gets a reply within milliseconds even when switched away, so the 30 s grace is not
  spent.
- Cons:
  - Every `sessionEvent` consumer (the `session` plugin's window-state save) is skipped on the threaded path, or must
    be marshalled to the blocked main thread, which defeats the purpose. Unity's profile loads `session`, though
    Unity does not restore compiz window state from it in practice; this needs a check.
  - libSM/libICE have no per-connection locking, so the connection would have to be owned entirely by the new thread
    (round-1 #4). That includes:
    - `saveYourselfCallback` (`src/session.cpp`:213-218), which on **every** SaveYourself calls
      `setCloneRestartCommands`, `setRestartStyle` and `setProgramInfo`, and through them `SmcSetProperties`; the
      first two read compiz's own state;
    - `dieCallback` (:225-233), which emits `sessionEvent` and calls `CompSession::close()` before `_exit`.

    Each would have to move to the ICE thread, or be dropped on the threaded path.
  - It is a structural change to compiz core's session code, for at most about 30 s once E exists (see E), and about
    61 s without it, on background logouts only.
  - Upstream compiz is unmaintained, so this would be ours to carry.

**C. compiz stops making X round trips when it sees the VT go.**
- Not viable: it races (round-1 #8). The server ignores compiz 57 ms after `xf86VTLeave` (logs/07). compiz keeps
  running its loop for about 2 s until its first reply wait, the XSync in `handlePaintTimeout`
  (`plugins/composite/src/screen.cpp`:963). A logind `Active=false` or X event handler would run in that same loop,
  with no ordering against the server's suspension. Any reply wait it or anything else makes after the suspension
  blocks the same way.

**C′. Make compiz not an AIGLX client.** Rejected (round-1 #7): only an EGL/GLES build of compiz would avoid
`glxSuspendClients`, and Unity's compiz and its profile are built on GLX.

**E. cinnamon-session (ours) skips a client already known to be silent (round-1 #3).**
- In an inactive session, a client that "failed to reply before timeout" in QUERY_END_SESSION would be left out of
  END_SESSION, or given a short timeout there, instead of the full 30 s.
- Its end-session save is lost either way: it is the same client that did not answer a moment before.
- Gain: about 30 s (about 62 s → about 32 s). Nothing in compiz changes.
- Cost:
  - a change to the +unity8 grace logic we carry, with its own test (an ordinary slow client must still be honoured,
    as -014 round 2's `xsmp-slow.c` was);
  - a client that recovers between the two phases would be skipped. Not measured, and unlikely, because the reason it
    was silent is still in effect while the session is inactive.
- It is upstream-shaped as a follow-up of the merged PR #220 series, but it would be a separate task.

**D. Change Xorg's AIGLX policy.**
- Out of our scope. The suspension protects the GPU while the VT belongs to another server. It would also be a change
  to a core Ubuntu package for a delay of about 60 s at a seat nobody is using.

## Recommendation

A, with E as a separate follow-up task:
- **A:** close UNITY-20261017-002 with the cause recorded (README), a DECISIONS entry on fact 1, and no compiz change.
  This holds only because the return to the session is measured and compiz recovers (README, "Return to the
  session").
- **E:** the one change that shortens the background logout (about 62 → about 32 s), proposed as its own
  cinnamon-session task with a DC round and tests. Not part of this task.
- **B:** not recommended. Against A+E it saves at most about 30 s, for a structural change to compiz core that we would
  carry alone.

## Questions for the Challenger (round 2)

1. Is the return-to-session run (README, "Return to the session") enough to rest A on?
2. E as a separate follow-up task rather than part of this one: agreed?

## Round-1 findings and where they are answered

| # | finding | answer |
|---|---|---|
| 1 | the return to the session never measured | README "Return to the session" (logs/13): loginctl activate, VTEnter, AttendClient, compiz back in ppoll |
| 2 | the cost is about 62 s, not 30 s | fact 4, A's cost |
| 3 | option E (cinnamon-session) missing | E added, recommended as a separate task |
| 4 | B's cost understated | B's cons: SetProperties on every SaveYourself, Die's sessionEvent/close; compared with A+E |
| 5 | llvmpipe still a GLX client; glxinfo line from the probe's environment | README note |
| 6 | the second ignored client not identified | README states the limit |
| 7 | the EGL route not recorded | C′ |
| 8 | C's reasoning | C reworded (it races) |
