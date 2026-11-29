# UNITY-20261017-002 proposal: what to do about compiz's silence on XSMP while switched away

Agent B, 2026-11-29. **Round 1**, for the Design Challenger. No code exists, and none is proposed in this round
beyond a direction. The facts are in this card's README, "The blocked call and its cause".

## The facts the choice rests on

1. Xorg's AIGLX calls `IgnoreClient()` on every client that has made a GLX request, at VT leave, and resumes them at VT
   enter (`glx/glxdri2.c`:806, `glx/glxext.c`:652). This is xorg-server's documented behaviour for the DRI2 GL
   provider. It is not a VM or vmwgfx effect: llvmpipe gives the same result.
2. While ignored, none of compiz's X requests are read. Its main thread blocks at the first request that needs a
   reply. Here that is `XSync` in `CompositeScreen::handlePaintTimeout()`, 2 s after the switch. Any other round trip
   would block the same way.
3. compiz handles XSMP (`src/session.cpp`) on that same main loop: the ICE watch fd, then `IceProcessMessages`, then
   `saveYourselfCallback`. That callback emits `sessionEvent` to plugins (the `session` plugin reads X properties to
   save window state), then calls `SmcSaveYourselfDone`. So nothing on the XSMP path can run while the loop is
   blocked, and parts of it need X themselves.
4. The user-visible effect, a background logout that waits for compiz, is bounded since cinnamon-session +unity8: an
   inactive session gives its clients one 30 s grace, then logs "failed to reply" and ends (UNITY-20260927-014,
   published 2026-10-17). Measured again on 2026-11-29: the session ends; compiz stays blocked until its X server goes.
5. Foreground (active VT) logouts are unaffected: compiz answers within about 1 s (17.10 logs).

## Options

**A. No compiz change; record the cause, and close as a known upstream behaviour (recommended).**
- The block is the X server's policy, and compiz cannot make X requests while suspended. No change in compiz restores
  normal behaviour. A change could at best let compiz answer the session manager without X.
- The consequence is already bounded by +unity8.
- Cost: a background logout still takes about 30 s more than a foreground one, and compiz lingers until Xorg ends.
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
  - libSM/libICE are not thread-safe for a connection shared between threads. The connection would have to be owned
    entirely by the new thread, including `SmcSetProperties` (restart command and program info), which today run on
    the main thread at startup and in the callback.
  - It is a structural change to compiz core's session code, for a gain of about 30 s on background logouts only.
  - Upstream compiz is unmaintained, so this would be ours to carry.

**C. compiz stops making X round trips when it sees the VT go.**
- Not viable. compiz only learns of the switch through X or logind events handled in the same loop. The suspension
  starts at the server before the next request, and a request already sent blocks anyway.

**D. Change Xorg's AIGLX policy.**
- Out of our scope. The suspension protects the GPU while the VT belongs to another server. It would also be a
  change to a core Ubuntu package for a 30 s effect.

## Recommendation

A. Close UNITY-20261017-002 with the cause recorded (README), a DECISIONS entry on fact 1, and no package change. If
the DC thinks the 30 s matters, B is the only option that changes it, and it should be a separate task with its own
measurement of what the `session` plugin's save is worth in Unity.

## Questions for the Challenger

1. Is there an option I missed that lets compiz answer the session manager without X, short of B?
2. Is a ~30 s longer background logout (bounded by +unity8) acceptable as the resolution, given that foreground
   logouts are unaffected?
