REVISE. The cause is right in its core and the four lines are right, but they do not cure "the profile ends at Default". That comes from the setter itself and needs a second, very small change there.

# Design review, UNITY-20261229-006, 2026-12-29. By reading; nothing built or run
S = unity-shared/UnitySettings.cpp, T = tools/compiz_config_profile_setter.c, G = compizconfig/gsettings/gsettings_backend_shared/ccs_gsettings_backend.c, M = compizconfig/libcompizconfig/src/main.c.
[M] = from memory of dconf, whose source was not opened.

## 1. The order of events
Confirmed: a new context writes "Default" (M:281 -> 3366 -> G:59, 181-199, no profile yet), and later the configured name, when core's settings are read (M:635). S:132-134 takes "Default" for "not low graphics"; low_gfx.changed (S:127, not 123) starts another setter.
More exact, switching ON from full graphics:
- The setter's first context passes "Default" and "unity" while low_gfx is still false: nothing happens.
- After the switch low_gfx becomes true. Then the setter opens a SECOND context, "for printing debug informations" (T:223-225). Its "Default" turns low_gfx to false and starts the setter for "unity".
So the ordinary switch is broken by the setter's second context, not by its first.

## 2. Why the profile ends at "Default"
Not by two setters: a setter always asks for "unity" or "unity-lowgfx". The second context writes "Default" and then the real name, and the program ends without g_settings_sync (T:224-227). The last write can be lost [M]. The same at the early return "already using" (T:206-210). The four lines hide this from Unity, but the key stays at "Default", and the row "right profile each time" can still fail.

## 3. Changes required
a) Take the four lines in S as proposed.
b) In T: remove the second context (T:223-225), and call g_settings_sync () before the early return (T:209). The line "Switched to profile" stays. This removes the main trigger and the wrong end value.
The four lines are still needed: CCSM and other programs open contexts as well.
The login check syncs already (tools/unity_active_plugins_safety_check.cpp:79).

## 4. "unity" as a passing value while low_gfx is true
The paper's sentence is not right. It happens in two cases, because low_gfx is set to true BEFORE the setter runs:
- at Unity's start, when low graphics is wanted and the profile is still "unity" (S:244-248);
- when the 3D check fails after the start (S:303-307).
The first context then passes "unity" (configuration file) and the handler sets low_gfx to false. No second setter follows, because UpdateCompizProfile finds "unity" as the present value and returns (S:289); "unity-lowgfx" sets it right again. What remains: a short change of low_gfx there and back, and a tiny race, as the profile is read twice, in the handler and in S:289. The mirror case exists too (full graphics wanted, "unity-lowgfx" passing).
Optional, and cleaner: do not connect low_gfx.changed to UpdateCompizProfile (S:127); call it in OnSupports3DChanged instead. Nothing else in the tree sets low_gfx (S:133, 246, 306). Then watching the profile can never start a setter. Two lines; removes the race for good. At least correct the sentence.

## 5. Does anything rely on low_gfx following a foreign profile?
No. All other users read it for animation times, blur and textures. A foreign profile chosen while in low graphics keeps those reduced until Unity starts again; then Unity sets its own profile, as today (S:244-248). The paper should say "until Unity starts again", which includes a reload of its plugin.

## 6. The unit test
Sharp for the four lines: the old code fails at step 2. To add:
- count low_gfx.changed: none at both "Default" steps. That signal is what starts the setter.
- set "unity" first and reset the key at the end: the memory backend is shared by all tests of the program (tests/test_main.cpp:22).
- old code really runs UNITY_LIBDIR/compiz-config-profile-setter at step 2. On a machine with Unity installed that can change the user's own profile. Show the failing run in a build root only.
The test does not see the setter's part (3b); the rows must.

## 7. Rows
As proposed, plus: after each change wait until no setter runs, then compare BOTH current-profile and the profile in ~/.config/compiz-1/compizconfig/config with the wish. Once each with only (a) and only (b), to show that both are needed. Once a start of Unity with low graphics wanted and "unity" set.

## Not checked
dconf source; CCSM's own code; whether the journal of the measured runs shows the order of section 1. No tool or hook refused anything.
