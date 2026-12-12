# Verifier: unity +unity17 at f4a51334 (source and unit tests only), 2026-12-10

Verdict: **INCOMPLETE**. No blocking defect in the code. Independent subagent; summary of its report.

1. **Blocking for PASS:** two tests that round-3 condition 5 requires are missing, and the card did not say so: Close with
   an OWN_INHIBITED pending, and a stale OWN_INHIBITED dropped silently. The code behaves correctly: the Verifier's own
   versions of both pass on f4a51334 and fail on 62adc60a.
2. **Low:** the silent stale drop also applies when the caller is not the session manager (GnomeSessionManager.cpp:391-397).
   In non-interactive mode, with an external inhibited reboot pending, another client's Open(logout) without inhibitors
   gives only ConfirmedLogout; 62adc60a gave Canceled, then ConfirmedLogout (run by the Verifier). By reading, cinnamon-session
   +unity10 would then end the session past the inhibitor. indicator-session does not send Open in that mode.

Confirmed:
- The code matches the approved table and conditions 2, 3, 4, 6 and 7. No Open from the session manager confirms an
  external request without the user, and no path leaves the user unable to log out.
- f4a51334: a mutant whose Close keeps the pending action fails this test, and no other test of the branch catches it.
- The fixture change is identical in both trees and absent from the package branch, and masks nothing found. Without it
  the same results came from a native build (+unity17 11 runs, the same five failures on 62adc60a).
- The built trees and tarballs match the commits plus the harness changes; u17.txt and base.txt match the raw logs.

Corrections to the card:
- "Without the fixture the suite runs no test" is too strong. It is a timing race, seen in our sbuilds.
- The fixture's docstring was wrong about ALREADY_OWNER: the manager's own server loses the name ("DBus name lost" in
  both logs). Harmless, because its objects are registered when the bus connects.
- The harness filter leaves out the six parameterised InteractiveMode cases. They pass on both versions in the native
  build.

Other notes:
- A Close already on its way when the user clicks clears the new own request; the user gets one extra dialog.
- OwnInhibitedRequestConfirmsOnlyWithoutInhibitors does not check that a refresh opens no second dialog.

The native build used this machine's libnux 4.0.8 (0ubuntu13, not our +unity3). Nothing was tested live.
