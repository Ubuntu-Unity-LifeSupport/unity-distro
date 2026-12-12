# Verifier round 2: cinnamon-session 6.4.2-1+unity12 at 4cf58c2, UNITY-20261017-003 part 2 (2026-12-12)

An independent read-only subagent. Round 1 (at 20e74cc) was FAIL on evidence with no code defect; its finding 5 was fixed in 4cf58c2 and the target suite rerun (logs/70-93).

VERDICT: PASS
REVIEWED

I found nothing blocking. 4cf58c2 is correct and matches the design. Every row in the README "Part 2" table is backed by an r2 record log from the 4cf58c2 build, and the provenance checks out end to end. I did not reproduce anything on a VM, so this is REVIEWED, not INDEPENDENTLY_REPRODUCED.

**1. The 4cf58c2 fix is correct**
- `csm-system.c:120-124`: a backend with no re-read method (ConsoleKit) now returns TRUE.
- `csm-systemd.c:229-231`: with no logind session to read, it returns TRUE and the values stay as they are. A failed GetAll still returns FALSE.
- `csm-manager.c:1679-1696`: the condition is `(! refresh && no_answer) || ! system_is_present`.
  - The re-read always runs, because it is the left operand.
  - An unreadable re-read without a timeout or NoReply falls through to the presence check on the old values, then to the Gtk fallback. That is design step 3 (DESIGN.md:158-163).
- Error matching works for what `g_dbus_proxy_call_sync` returns:
  - a local timeout is G_IO_ERROR_TIMED_OUT;
  - a remote NoReply maps to G_DBUS_ERROR_NO_REPLY, which GDBus registers, so `g_error_matches` hits even though the message carries the "GDBus.Error:" prefix (logs/85:23);
  - G_DBUS_ERROR_TIMED_OUT is covered as well.
- The other errors (NAME_HAS_NO_OWNER set by `open_shell_dialog` at :5053, ServiceUnknown, G_IO_ERROR_CLOSED) correctly lead to the Gtk fallback.
- There are no other callers of `csm_system_refresh_presence`, so making the NULL case return TRUE changes nothing else.
- `gboolean no_answer` is declared after statements (:1679). That is C99 and the build log has no warning for it, but the surrounding code declares at block top. Style nit only.

**2. The README table against the record logs**
- **Build identity:**
  - logs/70 shows deb 98f10f8a… and an installed binary of d108ef36….
  - I extracted the gated deb into my scratchpad: its binary hashes to d108ef36…, and it contains the new reason string.
  - I unstripped it with the dbgsym ddeb: the result is 7282d60d9b47c14a, the running-binary hash in logs/71-75, 77 and 89-93.
  - logs/76 and 78-88 have no hash line of their own, but they are the same boot (20:56:01) and the same csm pid (2282).
- **Each row matches its log:**
  - T1b (72): requester compiz, cancelled "locked", one Close, no Open.
  - T1 (73): grace 304.94→334.94 s, one CanReboot, "challenge", the guest stays up.
  - T3 (74) and T4 (75): warnings name the inhibitor or client plus "compiz (not responding)".
  - Unity's lock (77): cancelled 9 ms after the request.
  - T7a (76): second Open 3.000 s after the return.
  - T16 (80): the settle fires at 649.54 s, still 3 s after 646.54 s despite the cancel.
  - T5 (81) and T6 (82): no Open while not settled; the Open comes at settle.
  - T7b (83): Canceled at 733.80 s comes before "absent" at 733.90 s; the README states this as a limitation.
  - T12 (87): Canceled 1.7 ms after Open when unlocked; cancelled when locked. The +unity11 control (67) shows Open over the lock screen.
  - T13 (78, 88): deferred, then decided at a settle of exactly 3.000 s.
  - T15 (85): NoReply, a successful re-read, then the old Gtk-fallback cancel.
  - T11 (86): at most 8 lines a minute.
  - T10 (89, 90, 91): logout on SIGTERM; 31 s; 16 ms.
  - T8 (92): "block-weak", "unattended reboot: yes", then logind's reboot lines.
  - T2 (93): grace, "yes", reboot.
- **T8 and T10 are now covered by r2 runs.** The one dev-build row, Unity's own Shutdown in front (dev 38 on 7a90c9f), is justified: `git diff 7a90c9f..20e74cc` is a single g_message→g_warning change, and 4cf58c2 touches only the Open-failure path.
- **Failed and invalid runs are labelled and not used as support:** 79 ("does not test it"), 84 (FAILED; its header shows LockedHint yes before the "unlocked" key), 61 (INVALID), and 50-65 (superseded).

**3. Provenance**
- The manifest's source_commit is 4cf58c2. Its tree hash 9a1211bc equals `4cf58c2^{tree}`, and the branch HEAD is 4cf58c2.
- All 8 artifacts and the sbuild log match the manifest's sha256s. The build status is successful, the unit test reports Fail: 0, and there are no new warnings in csm-manager, csm-system or csm-systemd.
- `dpkg --compare-versions` confirms +unity12 > +unity11 > 6.4.2-1.
- The changelog trailer is Sat, 12 Dec 2026 16:43:14 +0000, which is UTC.
- All four commits (b262d1c, 7a90c9f, 20e74cc, 4cf58c2) are by NeiroNext <mihail.rozshko@gmail.com>, carry Assisted-by, have no Signed-off-by, and have Z commit dates.
- The three DEP-3 headers have From, Date, Subject, description and Assisted-by. They have no Forwarded field, which is consistent with the other patches of ours in the series.

**4. What is left from round 1**
Round 1's evidence FAIL is resolved and its finding 5 is fixed. Nothing blocking remains.

**Non-blocking findings**
1. **The branch 4cf58c2 actually changes is not tested live.** That is an unreadable re-read with or without a timeout or NoReply. T15 (85) only covers NoReply with a readable re-read, which behaved the same on 20e74cc. Covering it by review is reasonable, but the T9/T14 "review only" row should also list it.
2. **The T13 intervals in the README are nominal.** By csm's own t+ clock the requests came 0.60 s (logs/78: t+474.620→475.222) and 2.40 s (logs/88: t+776.723→779.125) after the presence change, not 1 s and 2.7 s. Both are still inside the settle window, so the claim holds.
3. **Part of the T5 row cannot be checked from its log.** The wording "the lock came before compiz's reply" is not visible in logs/81, because t12b.sh:50-51 filters out the "Response from end session request" lines. The outcome itself is shown.
4. **There is an unexplained gap of about 6.4 minutes after the T8 reboot (logs/92).**
   - The reboot was at about 19:18:07Z, and the journal's boot 0 starts at 21:18:02 EET.
   - But `uptime -s` reports the boot at 21:24:31, which points to a guest stall or clock step.
   - The README does not mention it. It does not affect T2, whose header shows +unity12 and 7282d60.
5. **Nits:**
   - The reason string "not in front any more" (code) differs from DESIGN.md's "no longer in front".
   - The Cancel patch's DEP-3 description and the changelog don't mention the Open-failure rule.

My scratch files (patched tree, extracted debs, unstripped binary) are in /tmp/claude-1000/-home-claude/b7902aab-1709-4ec2-8775-3ae2d48a2d1f/scratchpad/ under cs2, deb12, dbg12 and cs-unstripped. Nothing in the repo was changed.
