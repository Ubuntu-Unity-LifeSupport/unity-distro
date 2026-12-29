# Verifier: UNITY-20261229-010, notify-osd 0.9.35+20.04.20191129-3+unity3

Verdict: **INCOMPLETE**. No defect found in the code, the packaging or the build. Two cells
of the test table and several numbers in the card have no record, and one says more than its record.

Read only, 2026-12-29, card at `66e813a4`. Source read in a scratch copy (`git archive e51d97b`, `patch -p1`: all four apply, no fuzz).

## 1. Code: PASS
- `grep gtk_main_quit|exit|forced|FORCED|_arm_` in src/: only `main.c:89` is left (NameLost). Nothing in
  tests/ refers to the removed code; `held_is_empty` is still used in stack.c. main() returns 0 if the name is
  taken or lost, or if the session bus can't be reached.
- Ids: `stack_alloc_id` skips 0 and every id shown or held, so a wrap of the 32-bit counter is safe.
- 0004: all six connections pass the bubble (a GObject) as object, flags 0; callbacks unchanged. GLib drops the
  handler when the bubble is disposed, and holds a reference during the call. A bubble freed in its own
  "completed" handler is therefore freed after the handler returns. `bubble_dispose` chains up.
- By reading, 0004 fits: `bubble_fade_out` overwrites `priv->timeline`, and `bubble_hide` stops only the last one,
  so an earlier timeline could call `fade_cb` for a freed bubble.
- Other plain pointers to a bubble: the redraw, pointer and time-out sources are removed in `bubble_dispose`; the
  window's handlers go with the window; `sync_bubble` is cleared in `close_handler`. No other stale one found.

## 2. Packaging: PASS
- `dpkg-deb --ctrl-tarfile`: conffiles, control, md5sums, preinst. No postinst. The preinst is the one of +unity2.
- The drop-in is at `/usr/lib/systemd/user/app-notify\x2dosd\x2dunity@autostart.service.d/50-restart.conf`, 0644,
  four lines as in the source; `gate/rows.txt` shows systemd reading it.
- Restart: SIGSEGV and SIGKILL yes (rows). Exit 0 no (rows, name taken). Exit 1 no and SIGTERM no: from systemd's
  rules, no row. The card does not name SIGTERM: a plain `killall notify-osd` still ends it until the next login.
- `on-failure` is sound: `always` would loop while another program has the name. The generator on this machine
  writes `ExitType=cgroup` and `Restart=no` (`strings`), as the card reasons. unity-session has the same three lines.
- Update from +unity2: its only scripts were preinst and postinst, and the old postinst is not run with
  `configure` in an upgrade. `gate/rows.txt`: pid 5555 before and after.

## 3. Build: PASS
- Manifest: source commit `e51d97b`, tree `5fe1ebe6` = `git rev-parse e51d97b^{tree}`. The log and all seven
  artifacts match by sha256. debian/ in the source package is identical to the commit. The tested deb is `6926078c`.
- Status successful; test-held 1 of 1; lintian 2 warnings (gnome-common, no-qa-in-changelog). Compiler warnings in
  stack.c and bubble.c: the same set as in the +unity2 log.

## 4. Numbers and rows
Memory table: 28.7, 30.8, 32.3, 34.3, 93.0, 92.0 agree with `gate/memory/`. These agree with their records: 510
on both versions, both updates by `notify-send`, five ends, name taken and taken over, +unity2 after a bubble, volume keys on +unity2.

| Card | Record |
|---|---|
| 7.3 MB after the start | none |
| +unity2, crash before the first bubble: gone | none; `net.sh` always shows a bubble first |
| +unity3, crash after a bubble: back each time | none on +unity3; only +unity2 with a test drop-in, two crashes |
| update to +unity3: bubbles and volume key work | `notify-send: ok` only |
| published: end 10 s after the full-screen window, volume key without and with bubble | not in `published-500.txt` |
| new login: one process | heading only; `rows.sh` restarts the unit before it looks |
| locked: not on the lock screen | one sentence, pictures not kept |
| smoke.sh (as reworded in `66e813a4`): nothing lost | agrees with the files as they are now; see finding 4 |
| SIGSEGV and the core of the 0004 crash | `leak-sync.txt` has only "disconnected without replying" |

## 5. Findings
1. MEDIUM. The two crash cells above have no record. Run them on the gated deb or mark them.
2. MEDIUM. `rows.txt` "five more crashes" shows NRestarts=2, so five separate crashes and returns are not shown.
3. MEDIUM. The 0004 crash was seen on a test build with bubbles of 0.3 s. The card implies it; the patch header and
   PATCHES do not say it. The test build is not identified in `gate/memory/` (no hash or version).
4. MEDIUM. `gate/smoke-after.txt` in `d25f77e6` listed the failed unit `update-notifier-crash.service`; `66e813a4`
   removed that one line, nothing else. Neither card nor commit says why. Restore it and explain it, or say it is a new run.
5. LOW. The other rows of the table in 4: add the record or reword. "The crash named above" is described only below.
6. LOW. No remote-tracking branch here contains `e51d97b`; push it before the gate.
7. INFO. `tests/leak.py` with `sync` is the program that crashed the test build; it is public with the card. It
   needs the user's own session, so I see no security recipe in it.

Debian bug 640120 / 0.9.32-1: confirmed in debian/changelog (31 Jan 2012, "Closes: #640120"). The changelog claims
no more than the code does. Public text: no personal data beyond the maintainer's public address, no quotes.

## Not checked
The crash, pictures, the core, behaviour on a machine, gtk-nocsd's source, Ubuntu's own package, the server's branches.
