# compiz: no XSMP answer while the session is switched away (UNITY-20261017-002)

Owner: agent B (target2). Scope set by C on 2026-10-17: code reading and passive evidence only, report the finding
and stop, no fix.

```yaml
task: UNITY-20261017-002
title: compiz does not answer XSMP QueryEndSession while the session is switched away (inactive seat)
package: compiz (1:0.9.14.2+25.10.20250930-0ubuntu3+unity3 live)
target_series: resolute
status: cause identified (2026-11-29) - Xorg's AIGLX suspends every GLX client at VT leave (IgnoreClient); compiz's
  main thread then waits in XSync for a reply that only comes at VT enter. Not specific to the VM driver. Proposal in
  DESIGN.md
```

## Code reading

- compiz answers XSMP synchronously, inside its Glib main loop. The path is in `src/session.cpp`:
  - `iceNewConnection` adds the ICE fd with `screen->addWatchFd`;
  - `iceProcessMessages` calls `IceProcessMessages`;
  - `saveYourselfCallback` emits `sessionEvent` and then calls `SmcSaveYourselfDone` at once.
- The only plugin that handles `sessionEvent` is `session`, which saves window state with X property reads. Unity's
  profile loads it (`dconf read /org/compiz/profiles/unity/plugins/core/active-plugins` on target2). The blocking
  below starts before any SaveYourself, so that handler is not what blocks.
- compiz core has no logind, VT or "session active" logic.
- So without an answer there are two possibilities: the main loop is not dispatching the ICE fd, or cinnamon-session
  did not send the SaveYourself. `do_save_yourself` in `csm-xsmp-client.c`:403-450 can queue one behind an
  outstanding one.

## Measured (2026-10-17, target2; `probe.sh`, passive: /proc and ss, no ptrace)

target2: Clean-2 → live (InRelease 2026-10-17 07:48:02 UTC), cold Unity session, compiz-core
1:0.9.14.2+25.10.20250930-0ubuntu3+unity3, cinnamon-session 6.4.2-1+unity8. GL renderer "SVGA3D; build: RELEASE;
LLVM", direct rendering.

| when | compiz main thread (tid = pid 2778) | CPU ticks | ICE socket (inode 24254, peer: cinnamon-session's `/tmp/.ICE-unix/2161` 24255) |
|---|---|---|---|
| active (logs/01) | `ppoll`, wchan `poll_schedule_timeout` (the Glib loop) | 691 → 694 | Recv-Q 0 |
| switched away (`dm-tool switch-to-greeter`), +10 … +60 s | **`poll`**, the same wchan | 695, unchanged | Recv-Q 0 |
| switched away, `Logout(1)` (logs/02), +5 … +45 s | `poll` | 695 → 697 | **Recv-Q 16**: the SaveYourself is delivered and never read |

- The blocking call's arguments (`/proc/2778/task/2778/syscall`) are `poll(fds, nfds=1, timeout=-1)`. The thread made
  no voluntary context switch in 3 s.
- One fd and no timeout is how libxcb waits for a reply or a special event on the X connection, including Mesa's
  DRI3/Present waits. compiz has two connections to Xorg (fd 5 and fd 15).
- Which fd it is, and which call is waiting, is not visible without reading the stack (ptrace or uprobes), which is
  outside this task's scope.
- Another of compiz's unix sockets (inode 25308) accumulated 120 → 240 → 360 → 685 unread bytes while switched
  away. Its peer closed when the session ended, so the owner was a session process that exited. It was not
  identified.
- After the logout, cinnamon-session ended (the +unity8 grace). compiz never read its Die. It ended with the X server
  when lightdm closed the session: later, compiz, the session and Xorg 1150 were all gone.

## Answer to C's question

**The ICE message is waiting in compiz's socket; compiz's main thread is not in its event loop.** While the seat is
switched away it sits in a single-fd, infinite `poll`, a nested wait rather than the Glib loop's `ppoll`, and no
callback runs. cinnamon-session sent the SaveYourself: its queue path is not involved.

Not established, and the next step if C wants it: which X wait blocks. The two candidates by shape are an
`xcb_wait_for_reply` and a DRI3/Present special-event wait in the GL swap path. Telling them apart takes either a
user-space stack (ptrace, a gdb attach, or `eu-stack`) or uprobes on `xcb_wait_for_reply` and
`xcb_wait_for_special_event` with bpftrace, which our tracing notes already use.

## Before any fix: is it the VM's driver?

C, 2026-10-17: target2 renders with vmwgfx (SVGA3D) inside VirtualBox. Before anything is designed on compiz's side, it
has to be established whether the block is specific to that driver. For example, a DRI3/Present swap could wait for a
vblank that never comes while the VT is away. May's real hardware may behave differently. No fix code until then.

Next step, allowed by C, after the unity-gtk4-menu 0.14 target tests and not before: bpftrace uprobes on
`xcb_wait_for_reply` and `xcb_wait_for_special_event` (with a ustack if bpftrace resolves one) during a switch-away.
Passive, as in our tracing notes: no `-p`, `-B line`, no ptrace or eu-stack.

## Files

- `probe.sh` (`snap`, `idle`, `logout`)
- `logs/01-idle-switch.txt`, `logs/02-switched-logout.txt`

## The blocked call and its cause (2026-11-29, target2; `xcbwait.sh`, passive uprobes)

target2: Clean-2 → live (InRelease 2026-11-29 12:47:43 UTC), compiz-core 1:0.9.14.2+25.10.20250930-0ubuntu3+unity3,
cinnamon-session 6.4.2-1+unity8, libxcb1 1.17.0-2ubuntu1, xserver-xorg-core 21.1.22-1ubuntu1.3, mesa 26.0.8. The guest
clock was set from builder (40 days behind after the pause). Every run is a cold boot. bpftrace runs without `-p`, with
`-B line`, and its probes are filtered to compiz's main thread or to Xorg :0's pid.

**compiz side (logs/04, 05):** `xcb_wait_for_reply`, `xcb_wait_for_reply64` and `xcb_wait_for_special_event` in
libxcb, with the user stack at entry.
- About 2 s after `dm-tool switch-to-greeter`, one `xcb_wait_for_reply64` is entered and never returns.
- Its stack: `xcb_wait_for_reply64` ← `XSync` ← `CompositeScreen::handlePaintTimeout()+906` (libcomposite.so) ←
  `CompTimeoutSource::callback` ← the Glib main loop.
- `xcb_wait_for_special_event` (the DRI3/Present wait) is never entered.
- So the single-fd infinite `poll` of 17.10 is a **reply wait**: XSync's round trip to Xorg.

**Xorg side (logs/06, 07, 08):**
- Xorg :0 itself keeps working. A new client (`xdpyinfo` on :0, every 5 s) is answered throughout, also after
  Logout(1).
- Uprobes on Xorg's own entry points (`xf86VTLeave`, `xf86VTEnter`, `IgnoreClient`, `AttendClient`, `ClientSleep`,
  `ClientWakeup`) show the order:
  1. `xf86VTLeave` at the switch;
  2. 57 ms later, `IgnoreClient` twice, from a frame inside `/usr/lib/xorg/modules/extensions/libglx.so` called by
     `xf86VTLeave`.
  3. No `AttendClient` follows while away.
- The calling code in libglx.so (offset 0x3700b) logs "AIGLX: Suspending AIGLX clients for VT switch". Xorg.0.log has
  that line at the switch time.
- **Source**, xorg-server 21.1.22:
  - `glx/glxdri2.c`:806 `glxDRILeaveVT()` logs that line and calls `glxSuspendClients()`;
  - `glx/glxext.c`:652 `glxSuspendClients()` calls `IgnoreClient()` on **every client that has made a GLX request**;
  - `glxResumeClients()` undoes it at VT enter.
- An ignored client's requests are not read at all, so compiz's XSync, which is not a GLX request, gets no reply
  until the VT comes back.
- **The two clients:** one is compiz (its XSync never returns); the other was not identified (the probe read the client index from the wrong field of ClientRec). By `glxSuspendClients`' rule it is another client of :0 that has made a GLX request.

**Is it the VM's driver? (logs/09, 10) No.**
- The setup: `LIBGL_ALWAYS_SOFTWARE=1` in a user environment.d drop-in (test machine only, removed afterwards), and a
  cold boot. compiz's environment has it, compiz has no `/dev/dri` file open, and it maps libLLVM. So it renders with
  llvmpipe, not vmwgfx.
- The same happens: `xf86VTLeave`, two `IgnoreClient` from libglx.so, the AIGLX line, and compiz blocked in the same
  XSync.
- The suspension is the X server's GLX policy for any screen with the DRI2 GL provider (the standard Mesa/modesetting
  path, also on real hardware). It does not depend on how the client renders, or on vmwgfx.
- Not covered: a server with a vendor GLX (NVIDIA's own driver), which does not go through `glxdri2.c`.
- With llvmpipe compiz is still a GLX client: Mesa's software loader still sends GLX protocol requests such as
  QueryServerString and CreateContext, and `glxDRILeaveVT` suspends per server screen.
- The `GL:` line in logs/09 and 10 ("SVGA3D") is `glxinfo` run in the probe's own ssh environment, not compiz's.

**Logout while away (logs/06 vmwgfx, 10 llvmpipe):**
- compiz stays in the same XSync for the whole 90 s window;
- cinnamon-session (+unity8) logs "Client5 failed to reply before timeout" and ends after its grace;
- compiz was still running when the run ended. On 17.10 it ended with the X server later.

## Return to the session (logs/12, 13; round-1 #1 of the DC)

The earlier runs never returned: `dm-tool switch-to-user` only brings up the greeter's password prompt. This run
returns the way an unlock does, with logind activating the session (`loginctl activate`, as root on the test machine;
no password typed). It is a cold boot, the same probes, vmwgfx.

| s since boot | event |
|---|---|
| 148.40 | `xf86VTLeave`; 148.48 "AIGLX: Suspending AIGLX clients for VT switch", `IgnoreClient` ×2 |
| 148.4 → 211.4 | compiz main thread in `poll(1, -1)`, one `xcb_wait_for_reply64` (XSync) pending; `xdpyinfo` on :0 answered every 10 s |
| 211.11 | `xf86VTEnter`; "AIGLX: Resuming AIGLX clients after VT switch" |
| 211.39 | `AttendClient` ×2: the same two clients (the same ClientPtr values as the `IgnoreClient` calls) |
| 211.51 | the XSync returned after 62.8 s (`LONG kind 2 62819 ms`), about 0.12 s after `AttendClient`; by 216.5 the completed reply waits jump from 18 to 3191 (the backlog compiz works through after the resume), and the main thread is back in `ppoll` |
| 234.2 | session active, compiz in `ppoll`, completed waits increasing about 8 per 5 s |

compiz recovers within about 0.3 s of VT enter, with no intervention.

`loginctl activate` skips the greeter's authentication, but from the X server's side the return is the same as after
an unlock: the VT enter and the AIGLX resume. In this run compiz was already blocked at the "switched to the greeter"
mark (148.38 s), and in the earlier runs about 2 s later. That depends on when its next reply wait happens.

## Design review

DESIGN.md: round 1 REVISE (the return to the session not measured, the cost understated, option E missing), round 2
**APPROVE** (2026-11-29). The resolution is A: no compiz change, the cause recorded here and in DECISIONS. E is to be
filed as its own cinnamon-session task through C.

## Answer

compiz does not answer XSMP while switched away because the X server has suspended it, by design of Xorg's AIGLX, at
VT leave. compiz's single-threaded main loop is stuck in an XSync in its paint timeout, behind which the ICE socket
waits unread. Xorg, the GLX client policy and compiz's single loop are each working as written. The visible
consequence, a background logout that waits for compiz, is already bounded on our side by cinnamon-session +unity8's
grace (UNITY-20260927-014).
