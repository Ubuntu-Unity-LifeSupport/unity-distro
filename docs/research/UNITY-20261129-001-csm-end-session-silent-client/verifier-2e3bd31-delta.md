# Verifier: delta re-check 131b643 -> 2e3bd31 (2026-12-01)

An independent ephemeral general-purpose subagent, read-only.

VERDICT: PASS

**Findings**

1. **Delta.** `git diff 131b643 2e3bd31` changes two files and nothing else:
   - In `End-the-session-as-a-logout-when-it-is-ended-from-outside.patch`, one line is added, `manager->priv->logout_type = CSM_MANAGER_LOGOUT_LOGOUT;`, in the `default:` (before RUNNING) branch of `csm_manager_terminate`. The rest of that file's diff is the diffstat (92→93, 109→110), the index hash and hunk offsets moving by one.
   - In `debian/changelog`, only the rewording to "the session manager no longer asks logind to reboot or power off after that".

2. **Build manifest** (`build-unity9/…-build-manifest.json`) matches 2e3bd31:
   - The commit is 2e3bd31e41df…, and the tree 8a3db979… equals `git rev-parse 2e3bd31^{tree}`.
   - All 8 artifact sha256 values and the log sha256 match the files in `build-unity9/`.
   - The `.debian.tar.xz` unpacks identical (`diff -r`) to `git archive 2e3bd31 debian`.
   - Chroot is `resolute-amd64-20261129T135236Z`, and the sbuild log ends with "Status: successful" and "Lintian: pass".
   - Warnings in changed files are only the three existing ones: `csm-manager.c:3812` g_type_class_add_private, `csm-manager.c:1181` fscanf, `csm-systemd.c:351`.

3. **Debs and target logs.**
   - The hash prefixes in logs/30 (777e0a7e98262066, 4f9e16905233362c) match the build's debs. dpkg -i and dpkg -V return rc=0, and logs 31–41 each report 6.4.2-1+unity9.
   - Every row of the final-build table matches its log: P1 31.4 s, P2 32.0 s with Die, P4 0.5, P5 0.4, P6 1.0 with "taken from User.Display", removed, "ended from outside" and the guest still up, P7/P8 alive with IsSessionRunning false and gone after the slow client, P13 1.1, R2 0.4, R3 (log 41) gone 0.4 s after SIGCONT.
   - Log 40 is correctly marked invalid. Logout(1) came at t+13.39, the "org.gnome.Shell … without an owner" line shows the Gtk fallback ran, and the session manager was still alive 62 s after SIGCONT.
   - The claim that P9/P10/P3/R1/R4 are unaffected holds. The new line runs only when terminate is first called before RUNNING. P9 and P10 enter terminate in RUNNING, QUERY or END_SESSION (and terminate acts only once). P3, R1 and R4 do not call terminate at all.

4. **logs/23 (+unity8)** supports "P3 behaves the same". The grace timed out at 166.94 s, the return was at 172.53 s, and unity-session.service stopped at 173.27 s with no key sent. That is the same pattern as logs/15 on +unity9 (return 179.00 s, stopped 179.70 s).

5. **README and PATCHES.md.**
   - PATCHES.md now names 2e3bd31, and no "131b643" remains in it.
   - The README states notes 1 and 7 as fixed, with DC round 6 as the approval.
   - The README's known-gaps line names UNITY-20261201-011, UNITY-20261201-007 (P3), UNITY-20261201-006 and part 2 (UNITY-20261017-003). It also states `on_name_lost` as left to -011.

**Notes**

1. **Hang in the invalid R3 run (log 40), not tracked anywhere.** On the Gtk-fallback path, with Logout during startup, the session manager was still alive 62 s after SIGCONT, with a CRITICAL "Session not in running phase". No "ended from outside" line appears, so the terminate latch was not involved. Still, the hang is neither attributed nor tracked. Whether it is pre-existing on +unity8 is unknown. I suggest asking C for a follow-up ID to record it rather than only calling the run invalid.
2. **Build files left untracked, not ignored.** In `build-unity9/`, the `.buildinfo`, `.dsc`, `.debian.tar.xz` and `.orig.tar.gz` show as `??` in git status. The `.gitignore` rules for source files only cover `docs/research/*/build/`. Its comment says a `.buildinfo` is committed with its manifest, but here it is not. The 131b643 build had the same state.
3. **R3 dialog evidence.** Log 41 says "(screenshot from builder now)", but no PNG is in the card. The claim that it waits with the dialog therefore rests on "40 s: alive" and on the end 0.4 s after SIGCONT.
4. **PATCHES.md row out of date.** The End-the-session row still cites "terminate-session in 0.9 s" (the final run gives 1.0 s) and "Design Challenger APPROVE (round 5)", with no mention of round 6. These are small wording fixes.
