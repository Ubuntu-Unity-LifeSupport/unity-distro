# Independent verification, 2027-01-01

Read-only review of eb9f39c8 and 496013ca on f7b19de0 by a separate agent, with the build log, manifest and rows. It ran nothing on target.

Verdict: PASS WITH CONDITIONS. The conditions concern the card only and are met in README.md.
- The code does what the card says; no case found in which an icon is doubled, lost or moved compared with f7b19de0.
- After a deletion `g_desktop_app_info_new()` with a whole path gives nothing (run with GLib 2.88.0), so the icon is unpinned.
- The tests were not weakened; the one check that fell away could never fail.
- Sums of packages, manifest, log and source agree; the source in the package equals 496013ca; 667 tests started and passed; the changelog only adds lines.

Conditions: the address left in the setting after a deletion is new against +unity34; counts on icons of outside files; any path with /snap/ is cut; statements without a row file.
