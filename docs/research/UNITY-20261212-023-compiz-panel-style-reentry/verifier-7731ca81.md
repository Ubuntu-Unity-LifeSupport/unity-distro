# Verifier report: unity 7.7.1+26.04.20260306-0ubuntu3+unity19 (source 7731ca81)

An independent Verifier (ephemeral subagent, read-only), 2026-12-13. It had the code, the card, the build and the test
outputs, the summary target log and the screenshots. The raw traces stay private and it did not see them.

**VERDICT: PASS.** No finding blocks publication.

1. **Lifetime.** `idle_` is reset inside its own callback (GtkUtils.h:60-65). That is safe: `g_main_dispatch` holds a
   reference on the callback data until `SourceCallback` returns, so `DestroyCallback` (GLibSource.cpp:114-130) frees
   the `std::function` only afterwards. `~Source` (33-38) clears `callback_data_->self` first. The lambda uses only the
   live `Setting`.
2. **Members, priority and lost changes.**
   - Members are destroyed in reverse order, `idle_` first, so a destroyed `Setting` emits nothing.
   - The idle runs at `Priority::DEFAULT` (C2).
   - Two notifies in one turn give one emission with the current value. A notify during the emission gets a new idle,
     because the reset comes before the emit (C1, test 4). A→B→A in one turn emits A once, a harmless redraw.
   - The test is in the X target (tests/CMakeLists.txt:394) (C3).
3. **The only GtkSettings listener** is GtkUtils.h:57, checked with `git grep` at 7731ca81. ThemeSettings,
   FontSettings and DecorationStyle accept delivery one turn later.
4. **The tests are not vacuous.**
   - Exact counts and values are asserted, and the control proves the notify fires.
   - TearDown destroys the `Setting` before restoring the font.
   - u19.txt: 5/5, 4/4, 20/20 and 20/20, all exiting 0.
   - ctl.txt: exactly the three named cases fail (test_gtk_setting.cpp:64, :77, :118), with exit 1. Its compile lines
     carry `+unity18`, so the control is the old code plus the test only.
5. **Provenance.**
   - The manifest's source_commit and tree (6865ba93) are those of 7731ca81. The 14 artifact hashes and the log hash
     match. The tarball equals `git archive 7731ca81`.
   - The nux +unity3 build dependencies are identical in four places, the aptly pool included.
   - The trailer is 16:20:31 +0000, before the 18:14:41Z build.
   - Commit authorship and trailers are as required, with no Signed-off-by.
   - +unity19 > +unity18. cc3e71e9 is the published +unity18.
6. **Minor (fixed in the README):** "708 warnings" did not match any of the reviewer's three counting methods (705,
   731, 748). Every method gives equal totals for +unity18 and +unity19, with none in GtkUtils.h, GLibSource or the new
   test. The README now gives the method.
7. **Minor (fixed):** DESIGN.md "Tests" still said "at least 15 cold boots". C5 replaced that with "until at least 3
   exposed boots", and 4 exposed boots meet it.
8. **The target log supports the README without overclaiming.**
   - 13 rows. The trigger appears in boots 4, 7, 12 and 13; nested, unity-inside and SIGSEGV are 0, and NRestarts is 0.
   - All 8 `RefreshContext` calls came from the idle.
   - The crash-rate limitation is stated.
   - The clock in font16.png is clearly larger than in font11-back.png. boot13-exposed.png shows a normal panel but
     not the moment it was taken. font11-back.png is now cited.
