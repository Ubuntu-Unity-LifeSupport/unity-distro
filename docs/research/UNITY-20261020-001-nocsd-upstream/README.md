# GTK-NoCSD main 8e3e956: our two dialog fixes with gtk_window_close (UNITY-20261020-001)

Agent A, target `target-desktop`, 2026-10-20.

**Upstream:** both commits were merged into GTK-NoCSD main on 2026-10-20 as `bd30b83` and `a1f483e` (author NeiroNext,
the same changes as `232382e` and `1cd0172`).

```yaml
task: UNITY-20261020-001
title: our -029/-031 dialog fixes redone on GTK-NoCSD main 8e3e956 with gtk_window_close on the popped-out dialog's window
package: GTK-NoCSD (codeberg.org/MorsMortium/GTK-NoCSD) 8e3e956; no package of ours changes
status: merged upstream as bd30b83 and a1f483e (2026-10-20)
```

## Commits (branch `a/UNITY-20261020-001` on 8e3e956 in `~/work/a/GTK-NoCSD-1020-001`)

| commit | patch | change |
|---|---|---|
| `232382e` | `patches/0001-Close-popped-out-dialogs-when-their-parent-window-is.patch` | `adw_dialog_present` connects the parent window's `unrealize` (once per parent and dialog, `g_signal_connect_object`). If the parent is no longer among `gtk_window_get_toplevels()` (destroyed, not hidden) and the dialog's window is still transient for it, `gtk_window_close` on the dialog's window. |
| `1cd0172` | `patches/0002-Emit-closed-when-a-popped-out-dialog-is-force-closed.patch` | `adw_dialog_force_close`: for a dialog that is the content of its own window, `gtk_window_close` on that window instead of libadwaita's force-close. Other dialogs as before. |

- Both use `gtk_window_close` only while the dialog's `can-close` is TRUE; otherwise they behave as 8e3e956 (see
  "Where gtk_window_close is not enough").
- New symbols: `gtk_window_close`, `gtk_window_get_toplevels`, `g_list_model_get_n_items`, `g_list_model_get_item`,
  `adw_dialog_get_can_close`. No `GTKNoCSDCloseDialog`, no `adw_dialog_set_can_close`, no `adw_dialog_close` call.
- Author NeiroNext, `Assisted-by: LLM Claude Opus 5.5` (docs/CONTRIBUTING-UPSTREAM.md; as in our earlier GTK-NoCSD commits), no Signed-off-by, no comments added.
- Built with the project's Makefile on target-desktop (libadwaita 1.9.1-0ubuntu0.1, GTK 4.22.4+ds-0ubuntu0.1):
  0 warnings for 8e3e956, `232382e` and `1cd0172`. The 8e3e956 build has the sha256 B recorded in UNITY-20261019-001
  (`a7107bcb…`).

## Why gtk_window_close works (libadwaita 1.9.1, GTK 4.22.4)

- GTK-NoCSD presents every AdwDialog with no parent, so libadwaita puts it in a window of its own and connects that
  window's `close-request` to `window_close_request_cb` (adw-dialog.c:628-664).
- `gtk_window_close` on that window emits `close-request` (gtkwindow.c:1468-1484) → `window_close_request_cb` →
  `adw_dialog_close` (adw-dialog.c:594-601, 1929-1964). With `can-close` TRUE that clears the dialog's window
  pointer, emits `closed` once, and its own `gtk_window_close` returns at once (`in_emit_close_request`,
  gtkwindow.c:1475). The window is then destroyed. This is the path of the dialog window's own close button.
- libadwaita's `adw_dialog_force_close` on such a window sets `force_closing` (never reset) and closes the window
  without `closed`, leaving the dialog's window pointer set (adw-dialog.c:1979-1999). That is what Epiphany's
  Preferences hits on 8e3e956.
- Nothing keeps a pointer to the destroyed window:
  - libadwaita clears its pointer before the destroy;
  - GTK-NoCSD's window list holds weak pointers, and the `GTKNoCSDApplication` data sits on the window itself;
  - the `unrealize` handler goes when the parent or the dialog goes.

## Where gtk_window_close is not enough: can-close FALSE

`gtk_window_close` goes through `adw_dialog_close`, which for a `can-close` FALSE dialog emits `close-attempt` and
keeps the window (adw-dialog.c:1942-1944). The form without the `can-close` check (`gtk-window-close-only.diff`) was
built and run as well:

| harness case (`logs/harness-*.txt`) | 8e3e956 | gtk_window_close only | the commits |
|---|---|---|---|
| T5: can-close FALSE dialog, parent destroyed | dialog and window stay; no `closed` | the same, and a `close-attempt` sent to the app | as 8e3e956 |
| F3: `adw_dialog_force_close`, can-close FALSE | window closed and finalized; no `closed` | **window not closed**, a `close-attempt` sent, dialog not finalized | as 8e3e956 |
| F4: `force_close` from the `close-attempt` handler | window closed; no `closed`; 1 `close-attempt` | **window not closed**, 2 `close-attempt` | as 8e3e956 |

- libadwaita documents `can-close` FALSE + `close-attempt` + `adw_dialog_force_close` as the way to confirm before
  closing (adw-dialog.c:77-80). Without the check, `force_close` no longer closes such a dialog at all: each call
  asks the app again.
- With the check, a `can-close` FALSE dialog still gets no `closed` and stays when its parent is destroyed, as on
  8e3e956. Fixing that needs the `can-close` toggle (`adw_dialog_set_can_close` around `adw_dialog_close`), which our
  packaged 4.8-1+unity6 does.
- Epiphany's two dialogs never change `can-close`, so the Epiphany cases do not reach this.

## Build-time harness (our gtk-nocsd 4.8-1+unity6 debian/tests-src, `harness/`), under xvfb-run

| build | passed | failed |
|---|---|---|
| 8e3e956 | 7 of 18 (controls) | T1, T1b, T2, T3, T4, T5, T6, F1, F2, F3, F4 |
| `232382e` | 13 | T5, F1, F2, F3, F4 |
| `1cd0172` | 15 | T5, F3, F4: "closed" not emitted for can-close FALSE (behaviour as 8e3e956, above) |
| gtk_window_close only | 15 | T5, F3, F4, with the extra failures in the table above |

The harness expects `closed` for can-close FALSE dialogs too (what 4.8-1+unity6 does), so T5/F3/F4 are red for the
commits by design of the harness, not by a regression: their output there equals 8e3e956's.

## Target (target-desktop)

The stack: target-desktop on the live repository (InRelease Date 2026-10-20 08:49:15 UTC, nothing left to upgrade):
- libgtk-nocsd0 4.8-1+unity6 and libunity-gtk4-menu0 0.14 as packaged;
- epiphany-browser 49.2-3ubuntu1, libadwaita-1-0 1.9.1-0ubuntu0.1, libgtk-4-1 4.22.4+ds-0ubuntu0.1.

Setup notes:
- The guest clock was 1 d 15 h behind after the VM had been paused; it was set from builder at 09:16Z before
  `apt-get update`. So `uptime -s` in `logs/env.txt` reads 2026-10-19.
- The builds were installed as `/usr/lib/x86_64-linux-gnu/libgtk-nocsd-a1020-{base,r2}.so.0`:
  - 8e3e956 sha256 `a7107bcb…`;
  - the commits (`1cd0172` tree) sha256 `30d72e75…`.
- The http handler was set to a stand-in desktop entry, so epiphany asks to become the default browser.
- A warm system: one start and stop of epiphany before the runs.

Scripts, each a variant of B's `dlg.sh` (UNITY-20261019-001):
- **`e1020.sh`** (logs `run-029.txt`, `run-031.txt`):
  - the launch's `$!` is epiphany itself;
  - one SIGTERM, with up to 40 s to exit before a second one would be sent;
  - an abort is exit 134 or a GLib "Bail out!".
  - Its header names `32baba5`: the commit before the trailer was changed, with the same tree as `1cd0172`.
- **`e1020c.sh`** (log `run-031c.txt`) adds:
  - one window at start (`session_state.xml` removed, `restore-session-policy` crashed);
  - windows listed with `wmctrl` (managed toplevels of the process);
  - the preferences window's `WM_TRANSIENT_FOR` after both Preferences steps;
  - the form `ours` (the session order with the packaged gtk-nocsd 4.8-1+unity6).
- **`e1020d.sh`** (log `run-031d.txt`): `e1020c.sh` with the session kept, so epiphany starts with the windows the
  previous run left (1 to 11).
- **`e1020b.sh`** (log `run-031b.txt`): a first attempt at that. Its `restore-session-policy` value was rejected and
  its `xdotool` window lists include more than the main windows, so its window fields are not used (in its run 1 the
  recorded parent after "Preferences from window 2" differs from the window it took as window 2).

| check | preload | runs | result |
|---|---|---|---|
| -029: question open, SIGTERM at 15 s (`e1020.sh`) | the commits alone | 5 | 5 exit 143 on the first SIGTERM; the question in its own window each run |
| | our session order with them (libunity-gtk4-menu first) | 5 | 5 exit 143 on the first SIGTERM |
| | 8e3e956 alone | 5 | **5 aborts**, `assertion failed: (!ephy_shell)` |
| | none | 5 | 5 exit 143; no question window of its own (with no preload libadwaita embeds the dialog; not looked at) |
| -031: Preferences in window 1, a new window, Preferences from window 2, Escape, Preferences again, SIGTERM | the commits alone, one window at start (`e1020c.sh`) | 10 | alive after every step; exit 143 on the first SIGTERM |
| | our 4.8-1+unity6 in the session order, one window at start (`e1020c.sh`) | 10 | the same |
| | 8e3e956 alone, one window at start (`e1020c.sh`) | 3 | **3 aborts at "Preferences from window 2"**, `adw_dialog_present: assertion 'ADW_IS_DIALOG (self)' failed` |
| | the commits / 4.8-1+unity6, session kept, alternating (`e1020d.sh`) | 6 + 6 | all alive after every step; exit 143 |
| | the commits alone / in the session order, restored sessions (`e1020.sh`) | 3 + 3 | alive after every step; exit 143 |
| | 8e3e956 alone (`e1020.sh`) | 3 | 3 aborts at "Preferences from window 2", the same message |
| | none (`e1020.sh`) | 3 | alive after every step; **aborts at the final SIGTERM**, `g_object_unref: assertion 'G_IS_OBJECT (object)' failed` |
| | the commits alone, restored sessions (`e1020b.sh`) | 3 | alive after every step; run 3 **aborted at the final SIGTERM**, `assertion failed: (!ephy_shell)` |
| | 8e3e956 alone, restored session (`e1020b.sh`) | 1 | aborted at "Preferences from window 2", the same `ADW_IS_DIALOG` message |

- **The maintainer's case.** With one window at start (`run-031c.txt`), the preferences window is transient for
  window 1 after the first Preferences. After "Preferences from window 2" it is transient for window 2, the window
  opened by "new window". This held in 10 of 10 runs with the commits and 10 of 10 with 4.8-1+unity6, and again in
  the 12 kept-session runs (`run-031d.txt`). So the dialog reappears over the second window.
- **One SIGTERM.** Every run with the commits that did not abort ended on the first SIGTERM; no run needed a second
  one.
- **The one abort with the commits.** In 1 of the 25 -031 runs with the commits, epiphany aborted on
  `(!ephy_shell)` at the final SIGTERM, with the preferences dialog open.
  - That was `e1020b.sh` run 3, with a restored session of several windows.
  - It did not recur in the 6 alternating kept-session runs with up to 11 windows.
  - It was not seen in the 16 runs with 4.8-1+unity6 (10 + 6).
  - Intermittent `(!ephy_shell)` aborts at SIGTERM were recorded with our packaged +unity5 and +unity6 too
    (UNITY-20261017-010).
  - Not investigated further; with this few runs, a difference from 4.8-1+unity6 is neither shown nor excluded.
- **The no-preload controls.**
  - -031: without any preload epiphany aborts at SIGTERM after the Preferences sequence, with a different message.
    This is the stack behaviour UNITY-20261019-001 recorded on target2.
  - -029: B saw 5 of 5 aborts at SIGTERM without a preload on target2; here 0 of 5. Not investigated.
  - The commits are judged by the signatures: `(!ephy_shell)` with the question open (-029), and the abort at the
    second window's Preferences (-031).
  - With 8e3e956 these appear in 5 of 5 (-029) and 7 of 7 (-031) runs. With the commits they appear in 0 of 10 and
    0 of 25. The 25 -031 runs include the one SIGTERM abort above, which comes later in the sequence.
- In the 8e3e956 -031 runs the gapplication steps after the abort may start a second epiphany. One stderr file shows
  a second PID; it is not counted.
- Raw stderr of the `e1020.sh` runs: `logs/stderr/`.

## Files

`patches/` (git format-patch 8e3e956..1cd0172), `gtk-window-close-only.diff`, `harness/` (copied from gtk-nocsd 4.8-1+unity6 `debian/tests-src`), `e1020.sh`, `e1020b.sh`, `e1020c.sh`, `e1020d.sh`, `logs/`.
