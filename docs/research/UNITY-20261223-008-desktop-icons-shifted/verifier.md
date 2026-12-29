# Verifier: UNITY-20261223-008, unity-session 49.4+unity17

Verdict: **PASS**, with text findings (F1 to F6, none about the code's normal path).
Independent check, 2026-12-29, by reading and by harmless stand-ins on the
builder. No virtual machine was touched, nothing was built.

## 1. Code (`ae5c8d6`)

- `dash -n`: ok. `checkbashisms -f`: nothing. `\n` in the `sed` replacement is a GNU extension, fine on Ubuntu.
- Parsing, `reserved()` alone under dash with a stand-in xrandr:
  second monitor at +1920+360, both full: full; panel on the second only: reserved;
  Launcher on the first only: reserved; areas in another order: full; three monitors: full;
  monitor without an output: full; xrandr silent: full (so it waits for the limit).
  One full area over two monitors counts as reserved: the wait ends early, as before the change.
- The format string in `/usr/bin/xrandr` (` %d: %s%s%s %d/%dx%d/%d+%d+%d `) fits the expression. The parsed parts are numbers and ASCII names; no locale dependence seen.
- Limits, real values: no work area 29.4 s, full area 90.0 s, then nemo-desktop is started. The clock counts whole seconds, so up to 1 s short.
- Loop: sleeps 0.5 s in each round, no spin. Missing property, xprop or xrandr ends in a start at a limit. Two ways to wait longer, both remote: xprop itself hangs (no timeout), `/proc/uptime` unreadable (did not end in 100 s).
- Entry: `OnlyShowIn=Unity;`, other desktops do not run it. `X-GNOME-Autostart-Delay=2` is unchanged and comes before the wait.
- Depends: `dpkg -S`: xprop is in x11-utils, xrandr in x11-xserver-utils; both added. nemo is not a direct dependency (unity recommends it), as before.

## 2. tests/wait-cases.sh (limits shortened to 6 and 3 s): 8 of 8 as intended

    panel and Launcher                             icons after 0 s
    panel only                                     icons after 1 s
    full, limit 6                                  icons after 6 s
    no property, limit 3                           icons after 3 s
    full, xrandr silent, limit 6                   icons after 6 s
    comes after 2 s                                icons after 3 s
    two, one with a space in its name, full        icons after 6 s
    two, second reserved                           icons after 0 s

## 3. Build

- Manifest: source commit `ae5c8d656dea...`, tree `205d5dff07a2...` = `git rev-parse ae5c8d6^{tree}`. `sha256sum` of the log and all five artifacts equals the manifest.
- `.deb` against the commit: script `745315377dc9...` and entry `5b67243939a3...` identical; script is 0755. Unpacked source tarball against `git archive ae5c8d6`: `diff -r` empty.
- sbuild: Status successful; Lintian warn, 0 errors, 3 warnings (postrm twice, no manual page), none about the new files.

## 4. Counts from gate/rows.txt

- Reproduced: +unity17 7 of 7 and 3 of 3 right; +unity16 2 of 7 (O1, O5) and 0 of 3 right.
- Reproduced: nemo-desktop 0.75 to 1.74 s after the final area (N4, N3); area at most 24.7 s after the script's start (SN2); late rows 3 of 3 right.
- Only partly: "2.9 s before to 1.4 s after compiz" and "2.7 to 6.5 s before". The files hold 8 of the 15 wrong logins (-2.86 to +0.90 s) and 2 of the 5 right ones (-3.27, -2.70 s).
- Not in the files: the other 10 cold logins of "How often", all warm logins there, "3 of 3" and the compiz restart under Cause, row 3, row 4 (9 of 9; 0.8 to 1.4 and 2.6 s), row 5, "back within 6 s" of row 6, row 10, and which lightdm/light-locker each pair had.
- Right or wrong is the author's reading of pictures that are not kept (rows.txt says so); I could not check it.

## 5. Claims

- Named as not tested or not covered: two real monitors, fast disk (for the frequency), the 90 s limit on the machine, a user's own entry, the unknown cause in nemo.
- Conffile row: Enter, Y and no terminal agree with the record. The changelog says no more than was shown.

## 6. Smoke

`diff` gives one added line, `nemo-desktop`. The section lists command lines of the session's processes through `sort -u`, so two processes with the same line show as one. The card's explanation fits this, and unity-indicator-appearance shows the same pair in both files. The files do not show the number of processes or which one is the helper.

## 7. Public text

No personal data beyond the maintainer address already public in the changelog; the VM password is a test one. No security recipe. See F2 and F3.

## Findings

- F1 (low to medium) Card, row 2: "By the limit nemo-desktop started before the area came" is an inference, as its start was not noted. For 31 and 32 s the margin is only 1 to 2 s plus the start of compiz; once the property exists the limit is 90 s. Say "should have started", or record the start.
- F2 (low to medium) Card, line 6: a quoted outside report without a source. If it comes from private correspondence, drop the quotation; I could not tell.
- F3 (low) Card, row 2: "freezing compiz without asking first" is an internal matter; "a further run is left out" is enough.
- F4 (low) PATCHES says "the panel and the Launcher have reserved their place"; the script is satisfied by either one, settled for 0.5 s. The card's "Not covered" names this only for two monitors.
- F5 (low) Card: state that rows 3 to 5, 10 and part of "How often" have no record in the repository.
- F6 (note) `build/` is not committed (`git status`: untracked).

## Not checked

Behaviour on a machine, the pictures, cinnamon-session's phases and restart, nemo's source, real xprop/xrandr output on two monitors, the published +unity16 binary.
