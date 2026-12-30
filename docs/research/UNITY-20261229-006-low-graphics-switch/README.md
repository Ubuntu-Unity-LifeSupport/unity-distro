# UNITY-20261229-006: the "low graphics" switch in Appearance did not always take effect

Package: unity. In unity 7.7.1+26.04.20260306-0ubuntu3+unity32. Machine: target-desktop-2, 2026-12-29.
Tested only as part of +unity32. Published with it on 2026-12-30.

## What a person sees
Settings, Appearance, low graphics switched on or off: often nothing changes, or the window manager's profile ends at "Default" instead of "unity" or "unity-lowgfx".
With +unity31, of 10 changes of the setting in a row 2 took effect at once.

## Cause
1. The setting `lowgfx` changes, and Unity starts `compiz-config-profile-setter` with the wanted profile. Right.
2. Every program that opens compiz' settings writes other names into `current-profile` for a moment, first "Default" (compizconfig, ccs_gsettings_backend.c). The switcher did so once more at its end, when it opened the settings again only to print them.
3. Unity took every name other than "unity-lowgfx" for "not low graphics" and started a second switcher, for "unity". The second undid the first, often before compiz looked.
4. The switcher ended without waiting for its last write, so "Default" could stay (by reading).

## Change
- UnitySettings.cpp: only "unity" and "unity-lowgfx" count; other names are passed over.
- compiz_config_profile_setter.c: the second opening is gone, and "no need to switch" waits for its writes as the ordinary way already did.

A profile of one's own, picked in CCSM while low graphics is on, now stays; before, Unity went back to "unity".

## Tests
| Test | Before | After |
|---|---|---|
| Unit test LowGfxFollowsOnlyUnityProfiles | fails at the first foreign name | passes |
| 10 times on and off, 4 s apart: key and configuration file as wished | not run in this form | 19 of 19, one switcher each time, compiz keeps its process (the first of the 20 steps changed nothing: low graphics was on already) |
| CCSM opened and closed while low graphics is on, 3 times | not run | low graphics stays, 3 of 3; no second switcher |

The package build runs no unit tests; they run in a chroot of ours.
The rows ran on 2026-12-30 on a build whose source differs from the final one (`c27f26de`) only in debian/changelog; all its programs and libraries are the same byte for byte.
On the final build itself, in a session whose compiz had been ended and had started again: off, on, off, each asked for by a plain "true" or "false": right each time, key and configuration file.
`gsettings reset` is not "off": it returns to the profile Unity was last started with (`UNITY_DEFAULT_PROFILE`).

## Not covered
- The setting changed twice within a second: two switchers for two wishes run side by side. Not tried in an open session.
- At Unity's start in low graphics, and when the 3D check fails, "unity" passes by for a moment and Unity's own state follows it there and back. No second switcher follows. By reading.
- compizconfig's habit of writing names it does not mean: the deeper cause, in another package.

Design and review: DESIGN.md, REVIEW.md (REVISE; both required changes taken, the optional one not).
