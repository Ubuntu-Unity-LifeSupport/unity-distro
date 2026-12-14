# CB pattern on unity-session 49.4+unity5 (target2, 2026-12-14)

target2 came from Clean-2, with the live stack of the reproduction and the built unity-session 49.4+unity5 (pkg/setup.log),
and ibus 1.5.34~rc2-1ubuntu0.1 as in the reproduction. There is no /etc drop-in.

Each run is cold-first.sh N U5CB: a cold start, `systemctl restart lightdm` as soon as the boot session's compiz exists,
then the measured Logout(1) of the session that restart started, at age 60 s or more. Scoring is by result.sh, as in
the README's (a). The per-boot facts come from cb-analyse.sh over the full user journal of each boot (journals/,
cb-analysis.txt).

| boot | boot session's unity7 at the lightdm restart | unity7 auto-restart | stop-sigterm timeouts | result.sh | longest user unit stop after the Logout |
|---|---|---|---|---|---|
| U5CB1 | exited, status=1 | no | 0 | closed, 1.99 s | unity-panel-service 1.37 s |
| U5CB2 | exited, status=1 | no | 0 | slow, 10.16 s | window-stack-bridge 10.07 s |
| U5CB3 | exited, status=1 | no | 0 | closed, 1.60 s | unity-panel-service 1.04 s |
| U5CB4 | exited, status=1 | no | 0 | closed, 1.32 s | unity-panel-service 1.03 s |
| U5CB5 | exited, status=1 | no | 0 | closed, 2.32 s | unity-panel-service 1.21 s |
| U5CB6 | exited, status=1 | no | 0 | closed, 2.01 s | unity-panel-service 1.28 s |
| U5CB7 | exited, status=1 | no | 0 | closed, 3.03 s | unity7 1.36 s |
| U5CB8 | exited, status=1 | no | 0 | slow, 29.10 s | unity-panel-service 25.59 s |
| U5CB9 | exited, status=1 | no | 0 | "hung" by the scope: user jobs empty at about 3 s, the scope stayed | unity-panel-service 1.54 s |
| U5CB10 | exited, status=1 | no | 0 | closed, 5.03 s | unity7 2.59 s |

Before the fix (README (a)), 9 of 10 boots hung. In each of them unity7 was auto-restarted and SIGKILLed at its 90 s
stop timeout.

**On +unity5:**
- unity7 was not auto-restarted in any of the 10 boots.
- No unit reached a stop-sigterm timeout.
- The new session's unity7 started normally.

**The three boots that were not closed:**
- **U5CB8, 25.6 s.** After the X loss, unity-panel-service exited 1 and its own `Restart=on-failure` restarted it 8
  times. The last instance connected and then blocked in a synchronous D-Bus activation of bamf, which ends at the
  25 s D-Bus timeout. Its stop waited for that call. This is DC point 6 and the design weakness in the README: other
  units also exit 1 and are restarted. It was bounded by the D-Bus timeout, not by a stop timeout.
- **U5CB2, 10.1 s.** window-stack-bridge blocked in a synchronous D-Bus call to BAMF ("NoReply") during its stop. Same
  family.
- **U5CB9, "hung" only by the scope rule.**
  - All user units had stopped about 3 s after the Logout. The next session's unity7 started 11.2 s after the
    Logout, including the lightdm restart.
  - Two ibus-daemon processes ran in that session: one `--daemonize --xim` and one `--replace --panel disable`. The
    first stayed in the logged-out scope (sleeping in poll) until the poweroff 126 s later, so logind kept the session
    "closing".
  - No unit or job waited on it.
  - The `--replace` start appears in 6 of the 9 CB boots before the fix whose journals were saved (CB2-CB10) and in 9 of these 10, so the double
    start is ordinary. The leftover daemon was seen only here.
  - This is unrelated to unity7.

In the boots that closed, the guest was powered off right after scoring, so the next session's start time was not
recorded.

## Pass criterion and residuals (C, 2026-12-14)

The criterion: no unit reaches a stop-sigterm timeout, and unity7 is not auto-restarted. The stop-sigterm *state* on
its own is not a criterion, because every unit stopped with SIGTERM passes through it. By this criterion CB is 10/10.
Before the fix it was 9/10 hung, each with a 90 s SIGKILL.

The next desktop after the lightdm restart came in 5.8-8.8 s in 8 boots and about 31 s in 2 (cb-xloss-phase.txt).
Before, it took about 2 minutes. In U5CB6 and U5CB7 the restarted unity-panel-service took 25.4 s and 25.6 s to stop
after the X loss. That is the panel's synchronous D-Bus wait, which the earlier "at most about 11 s" missed; the
Verifier found it. The gated build caps the panel's stop at 15 s (pkg/README.md, "Gated build").

The three outliers are observed residuals, not passes:
- **U5CB2, 10.2 s, and U5CB8, 29.1 s.** Other units are restarted after X loss and stall in synchronous D-Bus calls:
  window-stack-bridge, and unity-panel-service with its own `Restart=on-failure`. Follow-up UNITY-20261214-001 (unity
  package).
- **U5CB9.** A double ibus-daemon start left a daemon in the logged-out scope. Follow-up UNITY-20261214-002.
