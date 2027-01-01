# UNITY-20261226-004: independent check

Verdict: PASS WITH CONDITIONS. 2027-01-01, unity-greeter `c74d95f` and ubuntu-unity-settings `934e456`.

Read: the whole difference to the published version, the packaging, all commit messages, the changelogs, the borrowed translations. Run: a build in a test root, the tests of
the layouts (41), of the login (11) and of the translations; 12,000 random orders of events on the code that sets the layouts. The verifier used no display and no machine; the
rows on the test machine are the implementer's.

Conditions: both final packages once on the test machine in the order of the release; lightdm and light-locker as the settings package asks for them; texts corrected (done).
All three are met (by the implementer, after the check): the final packages had their round on 2027-01-01 (gate/target-test.txt), lightdm +unity5 and light-locker +unity10 are
published, the texts are corrected.
One small fault was found in the code that sets the layouts and repaired in `c74d95f`, with a test.

Left as known limits: several seats at one computer; a slow accounts service can change the layout while somebody types (the password is refused); a `setxkbmap` that hangs is
left alone.
