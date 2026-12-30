# UNITY-20261230-001: verifier, unity-session 49.4+unity18

Verdict: PASS

Second pass, on commit `05b19379` (rows repeated, texts changed). The first pass
was INCOMPLETE because of finding 1. The package is the same: source `6be3f29`, .deb
`52d0d51e...`. Read only: nothing was run on a test machine.

## Findings of the first pass

1. MEDIUM, closed. "Takes the password" had only a `Result=success` that proved
   nothing. Repeated with `pkexec /usr/bin/id -un`: first question exit 127 at
   04:09:29.854, 0.04 s after the agent ended; second question `root`, exit 0, 3.6 s
   after it was asked. The old line is marked in `gate/rows.txt`.
2. LOW, closed. The journal filter did not match the mount helper. The new one
   (`unity.x2dfallback`) does; log-out repeated: no line, none of the six there. The
   X server row was not repeated. Its claim, none started again, rests for the
   mount helper on the count 0 after 6 s, which is enough with a restart after 1 s.
3. LOW, closed. Now "ended six times": there at looks 1 to 6, not at the seventh,
   `ActiveState=failed`, NRestarts=6, all six there after the next login.
4. LOW, closed. "At once" is gone from README; the time is recorded.
5. LOW, closed but for one sentence. README now says that a program that ends
   itself with status 1 stays away. It does not say that after the limit of five in
   ten seconds the program is gone until the next login. Does not hold the release.
6. INFO, closed. `build/` is left uncommitted on purpose, for the gate step.

No new finding.

## Checked and right (first pass, not changed since)

- Change: six names in `AUTORESTART`; `systemd-escape` gives the same names as the
  package has. They equal the units in `gate/before.txt`, and in `gate/rows.txt`
  each is loaded with `50-unity-restart.conf` and `Restart=on-failure`.
- Drop-in: `Restart=on-failure`, `RestartSec=1s`, `RestartPreventExitStatus=1`.
  Nothing in the package sets a start limit: systemd's default, 5 in 10 s.
- Harm, by reading: none found. The unit starts a new one only after its own
  process ended; status 0 or 1 and SIGTERM are not followed by a restart.
- Build: manifest names `6be3f29`; all hashes equal it and `gate/target-test.txt`;
  the source tar equals the commit file by file.
- Against the published +unity17: same name, dependencies and maintainer scripts;
  six new files with their directories, otherwise only version, size, md5sums and
  changelog.gz differ.
- The other rows match their records. Changelog and `docs/PATCHES.md`: nothing
  untrue found.
- Screen locks: README says only "The screen lock was not looked at here."
