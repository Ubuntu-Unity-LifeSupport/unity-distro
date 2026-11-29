# UNITY-20261017-010: epiphany ended with SIGTERM at start-up - with and without any preload, 2026-11-29

Agent A, target `target-desktop`. Measurement only; no package changes.

```yaml
task: UNITY-20261017-010
title: intermittent (!ephy_shell) / dead-widget abort when epiphany is ended with SIGTERM during start-up with the default-browser question open; the run without any preload
verdict: unclear - the start-up abort did not reproduce on today's stack, with or without our libraries (0 of 82)
```

## Stack

- target-desktop, live repository (InRelease Date 2026-11-29 12:47:43 UTC), full-upgrade, nothing left to upgrade.
- Kernel 7.0.0-44, cold boot.
- Versions:
  - epiphany-browser 49.2-3ubuntu1;
  - libadwaita-1-0 **1.9.1-0ubuntu0.2**, libgtk-4-1 **4.22.4+ds-0ubuntu0.2**; both were 0ubuntu0.1 in October;
  - libgtk-nocsd0 4.8-1+unity6, libunity-gtk4-menu0 0.14;
  - light-locker +unity5, unity +unity14, unity-settings-daemon +unity16, cinnamon-session +unity8.
- The libadwaita and GTK updates fix spinners with non-Yaru themes, a printing crash and an AT-SPI crash. Nothing
  in them is about dialogs or shutdown.
- The session's `LD_PRELOAD` (from `systemctl --user show-environment`):
  `/usr/$LIB/libunity-gtk4-menu.so.0:/usr/$LIB/libgtk-nocsd.so.0`.
- The guest clock was weeks behind after the pause and was set from builder before `apt-get update`.

## Method (`e010.sh CHECK FORM T RUNS MODE`)

- Every run starts a fresh epiphany and ends it with one SIGTERM, with up to 40 s to exit. An abort is exit 134 or a
  GLib "Bail out!". The stderr of every run is in `logs/err/`.
- `FORM`:
  - `none`: no `LD_PRELOAD` at all;
  - `session`: the session's own `LD_PRELOAD`, unchanged.
- `CHECK q`: the "Set as Default Browser?" question open, SIGTERM after T = 3, 8 or 15 s. The http handler was a
  stand-in desktop entry, so epiphany asks.
  - Without a preload libadwaita shows the question inside the main window.
  - With gtk-nocsd it is a window of its own ("question windows").
- `CHECK p`: no question. Preferences in window 1, a new window, Preferences from window 2, Escape, Preferences
  again, then SIGTERM.
- `MODE`:
  - `first-after-boot`: the first epiphany start after a cold boot, one boot per run;
  - `warm`;
  - `cold`: page cache dropped before each start;
  - `keep`: a saved session of three windows restored at each start.
  - Every mode except `keep` starts with one window.

## Results (valid runs)

| check | mode | T | none | session |
|---|---|---|---|---|
| q | first-after-boot (`logs/run-first.txt`) | 3, 15 | 0 of 2 | 0 of 2 |
| q | warm (`logs/run-main.txt`, `run-rerun.txt`) | 3 / 8 / 15 | 0 of 6 / 0 of 6 / 0 of 6 | 0 of 6 / 0 of 6 / 0 of 6 |
| q | cold, page cache dropped (`run-rerun.txt`) | 3 / 8 / 15 | 0 of 3 / 0 of 3 / 0 of 3 | 0 of 3 / 0 of 3 / 0 of 3 |
| q | keep, three windows restored (`run-rerun.txt`) | 3 / 15 | 0 of 6 / 0 of 6 | 0 of 6 / 0 of 6 |
| p | warm (`run-rerun.txt`) | - | **4 of 4 abort** | 0 of 4 |

- **q: 0 aborts in 82 runs** (41 none, 41 session).
- The SIGTERM really came during start-up in many of them:
  - with the page cache dropped, no window was mapped yet at 3 and 8 s (windows 0) in 11 of the 12 cold runs at those
    times;
  - at 3 s in the first starts after boot, too.
- In the keep runs at 15 s every restored window showed the question: 3 question windows with gtk-nocsd, embedded
  without it.
- Two runs without a preload printed a `GLib-GIO-CRITICAL ... Error while sending AddMatch() message` from a
  `(process:2)`, but exited normally (143): `q-none-15-cold-152502-1`, `q-none-3-keep-154846-1`.
- **p without any preload: 4 of 4 aborts at the final SIGTERM**, `GLib-GObject-CRITICAL g_object_unref: assertion
  'G_IS_OBJECT (object)' failed`, which epiphany makes fatal. With the session's preload: 0 of 4.
  - This is the stack behaviour UNITY-20261019-001 (target2) and UNITY-20261020-001 (3 of 3) recorded.
  - It happens without any of our libraries. gtk-nocsd +unity6's force-close change happens to avoid it.
  - A crash file of one such run is kept privately, not here.

## Runs not counted (`logs/invalid-locked/`)

- The session locked through light-locker about 5 min after login (idle-delay 300, normal behaviour) at about
  15:15:48 UTC. The runs between then and 15:37 UTC ran with the greeter on VT 8. Compiz stopped updating
  `_NET_CLIENT_LIST`, so window counts read 0.
- These runs are listed in `run-main.txt` after "q none T=15 warm" and in `invalid-locked/`. They are q session T=15
  warm, both p cells, all cold cells, and a first keep series whose saved session was empty. They were repeated after
  unlocking with idle-delay 0 (`run-rerun.txt`).
- Their results were the same as the repeats: 0 aborts in q, p none 4 of 4.
- In this state `wmctrl -l` also failed with BadWindow on a window of an ended epiphany that compiz still listed.
  `e010.sh` therefore lists windows with `xprop` and skips windows that are gone.
- Script versions:
  - `run-main.txt` and `run-first.txt` ran with the earlier version (wmctrl listing, no `keep` mode);
  - `run-rerun.txt` ran with the version in this directory.

## Verdict for the card

**unclear.**
- On 2026-10-17 the abort was seen with our preload: cold first starts 4 of 5; warm about 1 in 4 to 1 in 10 in some
  cells.
- On today's stack it does not reproduce at all, neither with our libraries nor without any preload, in 82 runs that
  cover the same timings, cold starts and restored sessions.
- So it can be attributed neither to our libraries nor to epiphany.
- The only SIGTERM abort that reproduces today (p, 4 of 4) happens without any preload, so it is epiphany's or
  libadwaita's own. It is not the start-up abort of this card.

## Files

`e010.sh`, `logs/run-first.txt`, `logs/run-main.txt`, `logs/run-rerun.txt`, `logs/err/` (stderr of every run),
`logs/invalid-locked/`.
