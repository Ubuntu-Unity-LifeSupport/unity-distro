# UNITY-20261222-005: our published packages against the security notices of Ubuntu and Debian

State of 2026-12-24, with the outcome of 2026-12-25 added. Reading only; the
one package change that followed is UNITY-20261224-006.

## What was compared

The 40 source packages in our repository (from its served Packages index),
each with its base version: the Ubuntu or Debian version it was forked
from, which is our version without the `+unityN` suffix.

- Ubuntu's pockets for 26.04 (release, -updates, -security, -proposed) and
  Debian unstable, from the archives' Sources indexes: pockets.txt.
- Ubuntu's CVE tracker and Debian's security tracker per source, and the
  changelogs above each base: advisories.md (a delegated sweep; its "Gaps"
  section says what could not be reached or decided).
- For every notice that the base does not contain, our own published
  source, to see whether our patches contain it.

"Contained in the base" follows the trackers' fixed versions. Notices from
before 26.04 have no row for the series; they count as contained when the
newest fixed version of an older series is below the base.

## Result

No Ubuntu pocket has moved past any of our bases. 34 sources have no
notice at all. 185 notices are known for six sources; 33 of them are not
contained in the base version:

| Source | Notices | Not in the base | Not in our package | Judgement |
|---|---|---|---|---|
| xorg-server | 165 | 31 | **21** on 2026-12-24 | affected our users; 19 fixed in 2:21.1.22-1ubuntu1.3+unity3 (UNITY-20261224-006), one does not apply, one has no upstream fix; see below |
| lightdm | 12 | 1 | 0 | CVE-2026-129246 is fixed in ours since 1.32.0-6ubuntu4+unity3 (Debian's fix, DSA-6633-1); Ubuntu has it for 26.04 only in the esm-apps pocket |
| unity | 5 | 1 | - | CVE-2026-25918 is filed under this source name by the tracker but describes `unity-cli`, a tool for the Unity game engine; it is not about this package |
| compiz, indicator-datetime, unity-settings-daemon | 1 each | 0 | 0 | old, contained |

### xorg-server

Our package is Ubuntu's 2:21.1.22-1ubuntu1.3 with the upstream commits of
21.1.23 and 21.1.24 (`+unity1`, `+unity2`, September 2026). That covers 10
of the 31: CVE-2026-50256 to 50264 and CVE-2026-55999.

Not in our package on 2026-12-24, and not in Ubuntu's 26.04 package either
(the tracker says "needed" or "needs-triage"); fixed upstream and in Debian
unstable:

- X.Org Server 21.1.25 (Debian 2:21.1.25-1): CVE-2026-88812 and
  CVE-2026-93515 to 93524 and 93536, twelve in all;
- X.Org Server 21.1.26 (Debian 2:21.1.26-1): CVE-2026-109091 to 109096,
  109903 and 109904, eight in all;
- CVE-2023-5574 (low; Xvfb in a multi-screen setup; deferred by Ubuntu,
  open in Debian).

The twenty ids of 21.1.25 and 21.1.26 (as counted on 2026-12-24; one of them
turned out not to apply, see below) are memory errors in request handling
(XKB, XInput, GLX, RandR, XFIXES, Xv, XTest, XRes, present) that the
trackers rate medium. All but one need an X client that is already
connected and authenticated: a program running in the user's session, or
one let in over a forwarded display. The X server runs as root on our
systems (started by the display manager), so such a client could crash the
session or, as the advisories put it, possibly run code in the server's
context. One, CVE-2026-109091, is triggered by the data a monitor sends
(EDID). CVE-2026-109094 concerns 32-bit systems only; we publish amd64.

Who is affected: every user of our repository, and equally every user of
stock Ubuntu 26.04, whose xserver-xorg-core has the same gaps. It is a
local matter: nothing here is reachable from the network on a default
setup (the server is started with `-nolisten tcp`).

What it took: carrying the upstream commits 21.1.24..21.1.26 on top of
our series, as was done for 21.1.22..21.1.24. Done in
UNITY-20261224-006, published as 2:21.1.22-1ubuntu1.3+unity3
(`../UNITY-20261224-006-xorg-server-21.1.26/`). Its reading of the commits
corrected one count here: the two releases fix 19 of the 20 ids. The
twentieth, CVE-2026-93522, has no commit on the 21.1 branch; its fix
changes a buffer that this branch does not have, and Debian's tracker marks
xorg-server as not affected. CVE-2023-5574 stays open, without an upstream
fix.

Why it was not noticed: the existing watch (`xorg-watch.timer`) looks for
Ubuntu uploads above our base. It does not look at upstream releases, and
for this one package we are ahead of Ubuntu and so depend on upstream.

Two old records, CVE-2011-4818 and CVE-2019-17624, have neither a row for
26.04 nor a fixed version in the trackers. The first describes another
vendor's product; the second is marked not-affected for the one series
that lists it. Left as unknown.

## Sources where Debian or a later Ubuntu is ahead without a security entry

cinnamon-session (6.8.1 in Debian), ayatana-indicator-messages, libunity,
notify-osd, and later Ubuntu uploads of calamares-settings-ubuntu,
indicator-keyboard, indicator-sound, libcolumbus, nux, overlay-scrollbar:
no changelog entry above our bases names a CVE or a security fix
(advisories.md, "Other sources"). Upstream release notes were not read.

### The three that the daily check will name first (added 2026-12-25)

From the first run of the daily base check on, three sources are reported
once each because Debian unstable has a newer upstream version than our
base. Read against Debian's own changelogs on 2026-12-25 (every entry above
our base; lines naming a CVE or a security fix):

- lightdm, Debian 1.33.1-6 against our base 1.32.0-6ubuntu4: 8 entries
  (1.32.0-7 to 1.33.1-6). One names a security fix, 1.33.1-5 (urgency
  high): the patch 06_change-user-dirs disabled, CVE-2026-129246. Ours has
  that fix since +unity3 (see the table above). No other.
- cinnamon-session, Debian 6.8.1-1 against our base 6.4.2-1: 4 entries
  (6.6.3-1 to 6.8.1-1), none names a CVE or a security fix.
- ayatana-indicator-messages, Debian 24.5.2-3 against our base
  24.5.1-1build1: 3 entries (24.5.2-1 to 24.5.2-3), none names a CVE or a
  security fix.

So none of the three hides a known security fix that we lack. The alerts
are true statements about versions and can be acknowledged with this
paragraph. xorg-server is not among them: docs/apt/carried-upstream.json
says we carry upstream up to 21.1.26, which is what Debian has; it will be
named when Debian packages a newer release.

Xwayland is not built from our xorg-server and not installed by our
desktop. Ubuntu's xwayland for 26.04 has the same notices open; that is
Ubuntu's package and outside what we publish.

## Limits

- nux: Ubuntu's tracker search could not be narrowed to the package (its
  search matches substrings); "none" rests on the changelog.
- unity-gtk4-menu is ours alone; no tracker knows it.
- A notice without a CVE id (a USN alone) would not have been found.
- Upstream projects' own announcements were not read; what is said about
  upstream comes from Debian's and Ubuntu's changelogs and trackers.

## The regular check

`scripts/security_base_check.py` (docs/TESTING.md, "Ubuntu's updates of our
bases"): read-only, prints the sources whose base Ubuntu has overtaken in
-security or -updates, and with `--debian` those where Debian unstable
carries a newer upstream version than our base. Its verification is in
verifier-base-check.md. Since UNITY-20261225-001 it runs once a day from a
timer and raises coordinator alerts (`--alert`), and it knows how far
upstream's releases are carried (docs/apt/carried-upstream.json).
