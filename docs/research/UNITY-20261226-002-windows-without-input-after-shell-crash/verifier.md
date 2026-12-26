# Verifier: UNITY-20261226-002

Result: PASS WITH CONDITIONS on the first reading (2026-12-26), then PASS on the corrected card. Finding: the patch is
correct. Review status REVIEWED: the verifier read the code and the supplied logs, operated no VM, built nothing and ran
no test; all rows from the test machine are the implementer's.

Read and recounted by the verifier:

- Code, no defect introduced by the patch: the rectangle array is freed once on every path; the property is used only when
  it was read whole and its length matches its header; the shape event selection is kept; the final wrapper state equals
  the old code's in every combination of the option, the map number and the property; windows hidden by compiz itself are
  unmapped, minimized or shaded, so their hidden mark is not cleared.
- Shell killed, before: control 5 of 5, minimized 0 of 5, desktop shown 0 of 5; after: 5 of 5 each. Control series with a
  typed command 52 of 52. Orderly restart with the desktop shown: before 0 of 3, after 3 of 3. Ordinary cycles 20, 6 and
  5. Super+key 32 of 32.
- Clicks, one run per case: on +unity30 a click on the content of a window left by "show desktop" does nothing and the
  close button works; a minimized window has no frame. On +unity31 in both cases the shapes of the window and its frame
  equal those at opening, a click activates it, a typed command runs without Alt+Tab, the close button closes it.
- xeyes: the shapes are restored; it ignores clicks without a crash as well, so it is evidence for shapes only.
- The option `show_minimized_windows` off: the same on both versions.
- Traces of +unity30: every read of the property returned 0.
- Unit test: 13 checks, 0 failed; the original source fails 5; each of the four mutants fails and differs as recorded.
- Build: the five installed files match the manifest, the build directory and both hash lists; the manifest names
  `b6c25e8c`; the changelog has additions only, dated in UTC.

Conditions of the first reading, all met: a real click or the frame's input shape read (rows added); "Run and owed"
completed; two trace files replaced (the published version's had been overwritten by the prototype's and were taken again);
wording of the focus sentence, the measured gaps, one control command counted as not run, the void dialog runs.

Remarks of the second reading, taken in the card: a window that was not active can become active after the crash when it
is the topmost one (the control click rows, on both versions); the launcher was used by its keyboard shortcut.
Not changed, old code: `clearRectangles()` frees the array without clearing the pointer; the second commit's path is reached
only when the saved shape has rectangles (by reading).

Limits: many rows have one run; pointer and keyboard were virtual devices in one VirtualBox machine; not exercised live:
a program with an input shape of its own, a program that marks itself hidden, a shaded window carrying the property, the
second commit's path; UnityWindow's constructor has no unit test and the package build runs no unit tests; the Launchpad
links were not checked by the verifier.
