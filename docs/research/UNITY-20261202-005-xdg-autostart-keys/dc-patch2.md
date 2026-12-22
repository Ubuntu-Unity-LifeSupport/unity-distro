# Design Challenger, session-condition rule (2026-12-21): APPROVE

Change after the first cold boot on target (A1): indicator-application and unity-fallback-mount-helper, moved only for
`AutostartCondition=GNOME3 unless-session gnome`, started at +8.56 s instead of +0.75 s, because cinnamon-session
reaches its application phase about +8.5 s after graphical-session.target. Coordinator's choice: decide GNOME3
if-session/unless-session statically from the session name, identically in cinnamon-session and the generator.

Implementation: the condition parser and its kinds move unchanged from csm-autostart-app.c to csm-autostart-skip.c and
both sides call it; cinnamon-session sets the session name it loaded (`actual_session`, the manager's session-name),
the generator the session file's name; a session condition true for the session leaves the entry to systemd, a false
one keeps it (not started); no session name keeps it.

DC findings: same answer in both places (fallback path included: actual_session is the loaded file's basename); the
session name cannot change after fill and entries left to systemd never get condition monitors; same parser, so the
same quirks; no double start; nothing else statically decidable on target (only GSettings conditions); moved code
byte-identical apart from name and linkage.

Required: measure the rebuilt package on target (cold boot): no drop-in for the two units, both from their
`app-*@autostart.service` at about +0.7 s, no second instance, the other entries as in A1.
Optional, recorded in the README: (a) systemd starts a session-conditional entry unconditionally only while
`gnome-systemd-autostart-condition` is missing; (b) two qualifying sessions sharing a first desktop name with different
session names could disagree on an if-session entry (not reachable: only unity.session); (c) the delay-only entries
start at the application phase plus their delay (+10.6 s for 2 s), which is what the key means.
