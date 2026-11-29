# UNITY-20261017-010: epiphany ended with SIGTERM at start-up - with and without any preload, 2026-11-29

Agent A, target `target-desktop`. Measurement only; no package changes.

```yaml
task: UNITY-20261017-010
title: intermittent (!ephy_shell) / dead-widget abort when epiphany is ended with SIGTERM during start-up with the default-browser question open; the run without any preload
verdict: unclear, leaning away from our libraries - no abort on today's stack with or without them (0 of 82); seen once without any preload on 2026-10-19 with another signature
```

## Stack

- target-desktop, live repository (InRelease Date 2026-11-29 12:47:43 UTC), full-upgrade, nothing left to upgrade.
- Kernel 7.0.0-44, cold boot.
- Versions:
  - epiphany-browser 49.2-3ubuntu1;
  - libadwaita-1-0 **1.9.1-0ubuntu0.2**, libgtk-4-1 **4.22.4+ds-0ubuntu0.2**; both were 0ubuntu0.1 in October;
  - libgtk-nocsd0 4.8-1+unity6, libunity-gtk4-menu0 0.14;
  - light-locker +unity5, unity +unity14, unity-settings-daemon +unity16, cinnamon-session +unity8.
- The libadwaita and GTK updates name fixes for spinners with non-Yaru themes, a printing crash and an AT-SPI crash.
  None of these names dialogs or shutdown. Still, the stack under epiphany has changed since the earlier
  measurements below.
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
  - Without a preload libadwaita shows the question inside the main window. The script cannot detect it there, so
    every none run shows "question windows 0". It was checked once by screenshot: run `q-none-15-warm-155949`,
    `logs/q-none-15-embedded-question-1800.png`, `logs/run-shot.txt`, exit 143. It was not checked in each run.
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
  - with the page cache dropped, no window was mapped yet at 3 and 8 s (windows 0) in all 12 cold runs at those times,
    and in 1 of the 3 session cold runs at 15 s;
  - at 3 s in the first starts after boot, too.
- In the keep runs at 15 s with gtk-nocsd each restored window had its own question window (3). Without a preload,
  3 windows were mapped; whether each showed the embedded question was not checked.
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
  `_NET_CLIENT_LIST`, so window counts read 0. That matches UNITY-20261017-002: Xorg's AIGLX suspends compiz while
  its VT is left.
- These runs are listed in `run-main.txt` after "q none T=15 warm" and in `invalid-locked/`. They are q session T=15
  warm, both p cells, all cold cells, and a first keep series whose saved session was empty. They were repeated after
  unlocking with idle-delay 0 (`run-rerun.txt`).
- Their results were the same as the repeats: 0 aborts in q, p none 4 of 4.
- `logs/err/` also has 7 trial runs from while the window listing was being fixed, 15:33-15:38 UTC. They are not
  counted and are in no run log: `q-none-15-keep-153312/153422/153513`, `q-session-15-keep-153440/153529`,
  `q-none-15-warm-153545` and `q-session-15-warm-153738`. Each exited 143 (from the console) with no CRITICAL line.
- In this state `wmctrl -l` also failed with BadWindow on a window of an ended epiphany that compiz still listed.
  `e010.sh` therefore lists windows with `xprop` and skips windows that are gone.
- Script versions:
  - `run-main.txt` and `run-first.txt` ran with the earlier version (wmctrl listing, no `keep` mode);
  - `run-rerun.txt` ran with the version in this directory.

## Earlier measurements of the same point

| date, target | preload | case | result |
|---|---|---|---|
| 2026-10-17 target-desktop (A) | session (0.14 + gtk-nocsd +unity6) | first starts after a cold boot, T=15 | 4 of 5: 3x `gtk_widget_get_ancestor` dead-widget critical, 1x `(!ephy_shell)` |
| 2026-10-17 target-desktop (A) | our libraries, four combinations | warm, T=15 (4 runs per cell) | 0.14 + gtk-nocsd +unity5 1 of 4 `(!ephy_shell)`; the others 0 of 4 |
| 2026-10-17 target-desktop (A) | our libraries, several combinations | warm, T=15 (10 runs per cell) | 0 of 10 in every cell |
| 2026-10-17 target-desktop (A) | 0.13 + gtk-nocsd +unity5 | warm, T=3 (4 runs) | 1 of 4 `(!ephy_shell)`; other T=3/5/8 cells 0 of 4 |
| 2026-10-17 target-desktop (A) | our libraries | page cache dropped, T=15 (6 runs per cell) | 1 of 6 in two cells (dead-widget critical, `(!ephy_shell)`), 0 of 6 in the third |
| 2026-10-19 target2 (B, UNITY-20261019-001) | **none** | warm, T=15 | **5 of 5**: `adw_dialog_present: assertion 'parent == NULL \|\| GTK_IS_WIDGET (parent)' failed` |
| 2026-10-20 target-desktop (A, UNITY-20261020-001) | none | warm, T=15 | 0 of 5 |
| 2026-11-29 target-desktop (this card) | none / session | all cells above | 0 of 41 / 0 of 41 |

## Verdict for the card

**unclear**, leaning away from our libraries.
- An abort at this point was seen once without any of our libraries: B's 5 of 5 on target2 on 2026-10-19, with a
  different signature (`adw_dialog_present`) from the October ones with our preload (`(!ephy_shell)`, dead-widget
  criticals). Because the signatures differ, this does not show it is the same defect.
- On today's stack no form reproduces it in 82 runs: 0 of 41 with our libraries, 0 of 41 without any preload.
- n per cell is small. The cell with the highest October rate (session preload, first start after a cold boot,
  T=15, 4 of 5) has 1 run today; 0 of 1 is not strong evidence on its own. The other first-start cells (T=3, and
  none) have 1 run each.
- So it is attributed neither to our libraries nor to epiphany.
- The only SIGTERM abort that reproduces today (p, 4 of 4) happens without any preload, so it is epiphany's or
  libadwaita's own. It is not the start-up abort of this card.

## Files

`e010.sh` (the version that ran `run-rerun.txt`; its usage line omits `keep`), `logs/run-first.txt`, `logs/run-main.txt`, `logs/run-rerun.txt`, `logs/run-shot.txt`, `logs/q-none-15-embedded-question-1800.png`, `logs/err/` (stderr of every run),
`logs/invalid-locked/`.
