# UNITY-20261214-010: LibreOffice's document-recovery dialog shows as an unknown "?" launcher icon

```yaml
task_id: UNITY-20261214-010
package: bamf
target_series: resolute
issue: local; after LibreOffice was ended with SIGTERM, the document-recovery dialog of the next start appears in the launcher as an unknown "?" icon instead of under LibreOffice Writer
status: REPRODUCED (task DEFERRED)
issue_search_result: NOT_FOUND
source_version: 0.5.6+22.04.20220217-0ubuntu6
binary_version: 0.5.6+22.04.20220217-0ubuntu6
source_commit: UNKNOWN (archive source; no fork of bamf in our organisation yet)
observed: >
  The recovery dialog (WM_CLASS "soffice", "Soffice") is the first and only window of the new soffice.bin;
  bamf creates an application without a desktop file for it (icon application-default-icon), and Unity's
  launcher shows it as "?". 3 of 3 on target with unity +unity23 (and in UNITY-20261212-022 on +unity19
  and +unity21).
expected: the dialog is grouped under the LibreOffice application it was started as (here Writer)
reproduction: evidence/rec.sh (see "Reproduction")
evidence: evidence/ (rec-R1..R3.txt, rec-R2.png, fileopen.txt, existing-fix-discovery.txt)
root_cause: see "Root cause"
invariant: a LibreOffice window bamf cannot match by its class is matched by the LibreOffice command it was started with
existing_fix_result: NOT_FIXED
design_challenger_required: true
design_review_result: REVISE (round 1), recommendation DEFERRED
architectural_task: false
unknowns:
  - which LibreOffice code gives pre-document dialogs the generic "soffice" class (not needed for the fix)
  - other first windows of a fresh soffice.bin with class "soffice" (e.g. a "document in use" dialog) are expected to behave the same; not measured
```

## Reproduction

target-desktop, published stack (unity +unity23, bamf 0.5.6+22.04.20220217-0ubuntu6, LibreOffice
4:26.2.7.3-0ubuntu0.26.04.1). evidence/rec.sh: Writer from the dash, open ~/a1214/a1214text.txt with
Ctrl+O, type unsaved text, `kill -TERM` soffice.bin (LibreOffice writes recovery data), Writer from the dash
again. For each LibreOffice window it records WM_CLASS, the process (cmdline, unit, the env hints
`BAMF_DESKTOP_FILE_HINT` / `GIO_LAUNCHED_DESKTOP_FILE`) and bamf's `ApplicationForXid` with that
application's desktop file.

Results (R2, R3; R1's first launch timed out on LibreOffice's first start of the boot):
- recovery dialog "Восстановление документа LibreOffice 26.2", WM_CLASS `"soffice", "Soffice"`, process
  `soffice.bin --writer --splash-pipe=5`, unit `app-gnome-libreoffice\x2dwriter-<pid>.scope`, env
  `GIO_LAUNCHED_DESKTOP_FILE=/usr/share/applications/libreoffice-writer.desktop`;
- bamf: an application with desktop file `''`, name = the dialog title, icon `application-default-icon`;
  running applications: compiz only; the launcher shows "?" (evidence/rec-R2.png);
- after "Discard all", Writer's window (`libreoffice-writer`) joins the Writer application and the "?" goes.

Contrast in the same runs (FACT): "soffice"-class windows of a process that already has a Writer window
(the welcome dialog, "Tip of the day") are grouped under Writer. They join through bamf's transient-for
check, which applies to non-normal windows (bamf-matcher.c:1878-1890), not through any grouping by pid
(DC round 1, finding 3); the dialogs' window type and WM_TRANSIENT_FOR were not recorded. The recovery
dialog, the first window of its process, has no window to be transient for and nothing to join.

## Root cause

FACT, bamf `src/bamf-matcher.c` (0.5.6+22.04.20220217, same in upstream master 9183645), in
`bamf_matcher_possible_applications_for_window` for a window of class "soffice":
- class: no desktop file has `StartupWMClass=soffice`, and no desktop id "soffice";
- `_BAMF_DESKTOP_FILE` hint: none yet; `BAMF_DESKTOP_FILE_HINT` in the process env: not set (Unity does not
  set it; bamf does not read `GIO_LAUNCHED_DESKTOP_FILE`);
- process fallback (`bamf_matcher_possible_applications_for_window_process`): the exec string from the
  process is trimmed by `bamf_matcher_get_trimmed_exec`. Desktop files trim `libreoffice --writer %U` to
  `libreoffice --writer` ("libreoffice" is a good prefix, its options are kept); the process
  `/usr/lib/libreoffice/program/soffice.bin --writer --splash-pipe=5` trims to `soffice` (not a good prefix;
  `.bin` stripped). `soffice` is in no desktop file's exec table, so nothing matches.
- `is_libreoffice_window` recognises only classes starting with "libreoffice" or "openoffice", so the
  LibreOffice-specific handling (no `_BAMF_DESKTOP_FILE` hint written, splash/toolbar windows skipped) does
  not apply to "soffice" windows either.

FACT (evidence/fileopen.txt): started with a document, soffice.bin's cmdline carries the document too:
`soffice.bin --writer file:///home/mike/a1214/a1214text.txt --splash-pipe=5`.

Unity draws what bamf gives it: an application without a desktop file and with the default icon. The
mismatch is bamf's.

## Existing fix

NOT_FIXED (evidence/existing-fix-discovery.txt): bamf 0.5.6+22.04.20220217-0ubuntu6 in resolute and in the
two later series, upstream master unchanged in this code; no Ayatana fork; no Launchpad report of this case
(closest: LP #1097422, the recovered document window, 2013). LibreOffice's desktop files have used
`StartupWMClass=libreoffice-*` since 2013 and never "soffice"; LibreOffice's generic "soffice" class is a
known open upstream issue in another form (tdf#170674).

## Outcome: DEFERRED (Design Challenger round 1, dc-round1.md; C, 2026-12-19)

C's reason: fix needs a bamf fork, first publication and a StartupWMClass-filter bypass; cosmetic "?" while
the recovery dialog is open; corrected design kept in the card for when bamf is forked for another reason.

The Design Challenger found the first design wrong and recommended deferring:
- The proposed exec-trimming change alone would not fix the dialog. For class "Soffice" the class filter
  keeps a process-fallback candidate only if its desktop file has no StartupWMClass or the same class
  (bamf-matcher.c:1680-1693, 1804-1809); the real libreoffice-writer.desktop has
  `StartupWMClass=libreoffice-writer`, so the candidate `libreoffice --writer` would be dropped and the "?"
  would stay. A working fix must also let LibreOffice windows past that filter (for example, append the
  process candidates when the window counts as LibreOffice).
- bamf's test desktop files (tests/data/libreoffice-*.desktop) have no StartupWMClass, so unit tests built
  on them would pass even though the fix fails on a real system; tests need desktop files like the real ones.
- Further points for a later implementation: an app created from the dialog takes "Soffice" as its class
  (bamf-matcher.c:2040), so the later Writer window joins it only through the `!best` branch (1916-1919);
  restrict "options only" trimming to the libreoffice/ooffice/soffice prefix (`^soffice(\.bin)?$`, before
  the `.bin` suffix is stripped) and leave wine, steam, sol and unity-control-center unchanged; plain
  `soffice.bin` trims to `libreoffice`, which also matches xsltfilter.desktop; counting "soffice" in
  `is_libreoffice_window` drops "soffice" splash and toolbar windows from bamf (2278) and stops hints from
  RegisterApplicationForPid (1582, 2072); all bamf binaries would be rebuilt and published together.

The general alternative (the coordinator's point): matching on `GIO_LAUNCHED_DESKTOP_FILE` and its `_PID`.
`_PID` is the pid GLib spawned (the launcher wrapper, here 4807), not soffice.bin (4901), so an exact pid
check misses LibreOffice; an ancestor check catches every descendant, so windows with unknown classes of
programs started from a terminal or by a file manager would be folded into the terminal's or file
manager's icon, which is worse than a "?". It could only sit last, after the process stage and past the
class filter, and would help only apps launched through GIO. Spoofing is not a concern (a process decides
only its own icon). bamf upstream has been dormant since 2022, so either option means a fork we carry. The
LibreOffice-specific option is the narrower and safer one; not both.

Value against cost: the visible effect is a "?" launcher icon while the recovery dialog is open after a
LibreOffice crash, gone after one click. The cost is a new fork of a core component (bamf is not in our
archive), its first publication, a rebuild and publication of all bamf binaries, and a fix larger than first
assumed. Recommendation: DEFERRED, keeping this analysis and the corrected design; implement it if bamf is
forked for another reason.

The first design is kept below as written for round 1.

## Design (for the Design Challenger)

Candidate A (proposed), in bamf `src/bamf-matcher.c`:
1. In `bamf_matcher_get_trimmed_exec`, treat LibreOffice's binary `soffice.bin` (and `soffice`) as the
   `libreoffice` launcher, and for the `libreoffice` / `ooffice` / `soffice` prefixes keep only option
   arguments (those starting with `-`, without `=`), so that `soffice.bin --writer file:///… --splash-pipe=5`
   and the desktop file's `libreoffice --writer %U` both trim to `libreoffice --writer`; `soffice.bin`
   without options trims to `libreoffice` (the start center's `libreoffice %U`).
2. Count "soffice" classes in `is_libreoffice_window`, so these windows get the existing LibreOffice
   handling (no `_BAMF_DESKTOP_FILE` hint, which would otherwise pin a reused window to the first match).

Effect: a "soffice" window that is the first of its process is matched through the process fallback to the
module it was started as (`--writer` -> libreoffice-writer.desktop); windows with a `libreoffice-*` class
still match by class first; "soffice" windows of a running process still join by pid as today.

Rejected or weighed:
- B. bamf reads `GIO_LAUNCHED_DESKTOP_FILE` as a hint: GLib's companion `GIO_LAUNCHED_DESKTOP_FILE_PID` is the
  launched wrapper's pid, not soffice.bin's, and the variables are inherited by everything the launched
  app starts (a terminal's children would be pinned to the terminal); unsafe as a general rule.
- C. Unity hides or regroups applications without a desktop file: the wrong layer; Unity shows bamf's view.
- D. LibreOffice gives its pre-document dialogs a module class: an upstream LibreOffice change in a very
  large package, for one dialog class out of a generic one.
- E. A `StartupWMClass=soffice` desktop file: would group every "soffice" window under one icon regardless of
  the module.

Packaging: bamf is not in our archive and has no repository in Ubuntu-Unity-LifeSupport yet. A fix means a
new repository (the archive's 0.5.6+22.04.20220217-0ubuntu6 source, our patch as a quilt patch), version
0.5.6+22.04.20220217-0ubuntu6+unity1, and a first publication of this source package (May's reference).
Binaries: bamfdaemon, libbamf3-2t64, libbamf3-dev, gir1.2-bamf-3, bamfdaemon-dbg or -dbgsym as the archive has them.

Tests to settle with the DC: bamf's own unit tests (tests/bamfdaemon/test-matcher.c already has
`test_match_libreoffice_windows` with exec `soffice.bin`) extended with trimmed-exec and window cases
(soffice.bin with options, with a document URI, without options; a "soffice" window as first window); on
target the reproduction (expect the dialog under Writer), the start center, Calc/Impress started from the
dash, a document opened from the file manager, and LibreOffice windows switching modules.
