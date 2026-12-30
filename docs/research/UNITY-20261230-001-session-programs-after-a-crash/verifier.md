# UNITY-20261230-001: verifier, unity-session 49.4+unity18

Verdict: INCOMPLETE

The change and the build are right. One PASS in `gate/target-test.txt` has no
valid record (finding 1). Read only: nothing was run on a test machine.

## Findings

1. MEDIUM. "the second question shows the window and takes the password ... PASS".
   The window is proven (`gate/pictures/second-question.png`, 03:28). The password
   is not: the only record is an unlabelled `Result=success` in `gate/rows.txt`.
   No script in `tests/` prints that line. If it comes from `systemctl show` of the
   `ask-N` unit, it proves nothing: the unit is made with `--collect`, and
   systemctl gives `LoadState=not-found Result=success` for a unit that does not
   exist (checked on builder with an invented name). README "The next question
   works" rests on the same record. Repeat the row and keep the exit status of
   `pkexec`, or claim the window only.
2. LOW. "Log-out: ... no restart in the journal" and "The X server ends: none is
   started again": the journal filter in `tests/pkg1.sh` (`look`) has
   `unity..fallback`, which does not match `app-unity\x2dfallback...` (four
   characters; checked with grep: 0 matches). The mount helper is never seen in
   the journal part. That it is not running afterwards is recorded (count 0 after
   12 s and after 6 s).
3. LOW. "indicator-application ended seven times quickly": the record does not show
   seven. NRestarts=8 with two restarts from the earlier row leaves six. The result
   (systemd gives up, the other five go on) is recorded.
4. LOW. README: `gets "Not authorized" at once`. The error is recorded, no time is.
5. LOW. README "not after exit status 1 (the end of the X server)": true, but
   status 1 is also what a program gives when it ends itself with an ordinary
   error; it then stays away. Also not said: after the limit the program is gone
   until the next login, as before.
6. INFO. `build/` is not committed yet.

## Checked and right

- Change: six names in `AUTORESTART`; `systemd-escape` gives the same names as the
  package has, the dots in `org.gnome.Evolution` stay. They equal the units in
  `gate/before.txt`, and in `gate/rows.txt` each is loaded with
  `50-unity-restart.conf` and `Restart=on-failure`.
- Drop-in: `Restart=on-failure`, `RestartSec=1s`, `RestartPreventExitStatus=1`.
  Nothing in the package sets a start limit, so systemd's default holds: 5 in 10 s.
- Harm, by reading: an end with status 0 or 1 or by SIGTERM is not followed by a
  restart; another error status is, at most five times in 10 s. A new one starts
  only after the unit's own process ended, so the unit makes no second instance.
  End of the session: none of the six left in the record.
- Build: manifest names `6be3f29`, its tree hash is the commit's; log, .dsc,
  .changes, tar, .deb and .buildinfo equal the manifest; the .deb equals the hash in
  `gate/target-test.txt`; the source tar equals the commit file by file.
- Against the published +unity17: same name, dependencies and maintainer scripts;
  six new files with their directories, otherwise only version, size, md5sums and
  changelog.gz differ.
- Rows: 12 of 12 back after 1.1 to 1.3 s; package installed again; nm-applet
  switched off; smoke before and after equal; before: none of the six in 40 s.
- Changelog and the new row in `docs/PATCHES.md`: nothing untrue found.
- Screen locks: README and target-test.txt say nothing, not even "not looked at".
  Only the raw smoke lists name light-locker and a lockscreen unit.
