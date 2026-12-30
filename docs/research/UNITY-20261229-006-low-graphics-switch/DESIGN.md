# UNITY-20261229-006: the "low graphics" switch in Appearance can end in the wrong profile. Design, B, 2026-12-29

Tested only as part of unity +unity32.
## What a person sees
Settings, Appearance, low graphics switched on: Unity sometimes stays in full graphics, or its profile ends at "Default". Measured on the target, changing the setting itself: of 10 changes in a row 2 took effect at once as they should; the journal of one of the others shows two switchers, the second one undoing the first.
## Cause
1. UnitySettings.cpp: the key `lowgfx` changes -> Unity starts compiz-config-profile-setter with the wanted profile. Right.
2. Every program that opens compiz' settings writes current-profile for a moment: at first "Default" (its context has no profile yet), then the one from the configuration file (compizconfig, ccs_gsettings_backend.c:181-205). The setter itself does so, and it opens them more than once. So do CCSM and the check at the login.
3. UnitySettings.cpp:132-134 takes every value that is not "unity-lowgfx" for "not low graphics". So the passing "Default" sets low_gfx to false, and
4. low_gfx.changed is connected to UpdateCompizProfile (line 123): Unity starts a SECOND setter, for "unity". Both run at the same time; the last write wins.
By the same way low graphics can be lost when CCSM is opened (by reading, not tried).
## Repair
In the handler of changed::current-profile, look only at Unity's own two profiles:
    auto const& profile = GetCurrentCompizProfile();
    if (profile == CCS_PROFILE_DEFAULT || profile == CCS_PROFILE_LOWGFX)
      parent_->low_gfx = (profile == CCS_PROFILE_LOWGFX);
Four lines, one file.
## What changes besides
A person who picks a profile of their own in CCSM while in low graphics keeps it: today Unity throws them back to "unity". Unity's own low graphics state then stays as it was until the next login.
## Not covered
- The setting changed twice within a second: two setters for two different wishes still run side by side.
- "unity" as a passing value while low graphics is on: the setter reads the configuration file's profile, which is the last one set; it is "unity" only on the way from full to low graphics, when low_gfx is false anyway. By reading.
- compizconfig writing a value it does not mean: the deeper cause, in another package and used by every desktop with compiz. Left alone.
## Test
Unit test in tests/test_unity_settings.cpp: profile "unity-lowgfx" -> low_gfx true; "Default" -> stays true; "unity" -> false; "Default" -> stays false. Fails on the old code at the second step.
Rows: the switch 10 times on and off with 4 s between, before and after: right profile each time, one setter per change in the journal; CCSM opened and closed in low graphics.

## After the review (DC-1229-006.md: REVISE; its required changes are taken)
- compiz-config-profile-setter opened the settings a second time "for printing debug informations" after the switch. That is what set off the second switcher, and as the program then ends without waiting for the write, the profile could stay at "Default". This second opening goes; before "no need to switch" the program now waits for its writes as well.
- Corrected: "unity" does pass by while low graphics is on, at Unity's start and when the 3D check fails. No second switcher follows, only a short change there and back.
- Not taken (optional): connecting UpdateCompizProfile elsewhere. Left for a later change if the rows show that race.
