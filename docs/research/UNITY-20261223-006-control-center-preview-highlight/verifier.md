# UNITY-20261223-006: verification

Result: PASS (REVIEWED) (independent verifier, 2026-12-28, two rounds). No change of code was asked for.

Scope: reviewed both diffs, the settings-daemon code the preview goes through, the release build against the tested build and
its manifest, and the implementer's raw output and pictures from target2; nothing was independently reproduced on a machine,
and slideshows, adding or removing a picture, swapped colours and real hardware were not tested.

Round 1 (paper): the expected number of file opens in the card was wrong; the source link had no fixed revision; both corrected.
Round 2: seven corrections of wording in the card, the test record and the patch record (which theme the first pictures show,
what was counted before and after the theme change, the memory range, busy time instead of "ready"); all made after the review.

Seen in passing, not part of this: in Yaru-dark several icons of the overview are dark on dark and hardly visible, in +unity5 too.
